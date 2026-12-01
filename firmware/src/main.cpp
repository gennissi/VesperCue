#include <Arduino.h>
#include <ArduinoJson.h>
#include <AsyncJson.h>
#include <ESP8266WiFi.h>
#include <ESPAsyncWebServer.h>
#include <esp8266_peri.h>
#include "browser.h"

#ifndef STAGE_WIFI_PASSWORD
#include "wifi_private.h"
#endif
static_assert(sizeof(STAGE_WIFI_PASSWORD) >= 9 && sizeof(STAGE_WIFI_PASSWORD) <= 64,
              "Use an access point password of 8 to 63 characters.");

namespace {
constexpr size_t Fixtures = 16;
constexpr size_t Slots = 512;
struct Light {
  uint8_t r, g, b, level;
};
struct Patch {
  uint16_t first, count, r, g, b, master;
};
struct Look {
  size_t count = 4;
  Light lights[Fixtures]{};
  Patch patch[Fixtures]{};
  uint8_t fixed[Slots]{};
};
Look target;
uint8_t manual[Slots]{};
bool browserLook = false;
uint8_t grandMaster = 100;
uint32_t browserRevision = 0;
Light source[Fixtures]{};
String boot, last, cue, scene;
const char *lastAction = "";
bool blackout = true, hasLook = false;
uint32_t started = 0, duration = 0;
AsyncWebServer server(80);

uint32_t remaining() {
  const uint32_t elapsed = millis() - started;
  return elapsed < duration ? duration - elapsed : 0;
}
Light current(size_t i) {
  Light b = target.lights[i];
  if (blackout) {
    b.level = 0;
    return b;
  }
  const uint32_t left = remaining();
  if (left == 0)
    return b;
  auto mix = [left](int x, int y) -> uint8_t {
    return (x * left + y * (duration - left) + duration / 2) / duration;
  };
  Light a = source[i];
  return {mix(a.r, b.r), mix(a.g, b.g), mix(a.b, b.b), mix(a.level, b.level)};
}
void encodeLight(JsonArray array, Light light) {
  auto obj = array.add<JsonObject>();
  obj["rgb"] = (uint32_t(light.r) << 16) | (uint32_t(light.g) << 8) | light.b;
  obj["level"] = light.level;
}
void status(AsyncWebServerRequest *req) {
  JsonDocument doc;
  doc["controller"] = "Church-DMX";
  doc["firmware"] = "1.4";
  doc["grandMaster"] = grandMaster;
  doc["maxFixtures"] = Fixtures;
  doc["lastAction"] = lastAction;
  doc["boot"] = boot;
  doc["last"] = last;
  doc["cue"] = cue;
  doc["scene"] = scene;
  doc["blackout"] = blackout;
  doc["hasLook"] = hasLook;
  doc["remainingMs"] = remaining();
  auto live = doc["current"].to<JsonArray>(),
       desired = doc["target"].to<JsonArray>();
  for (size_t i = 0; i < target.count; i++) {
    encodeLight(live, current(i));
    encodeLight(desired, target.lights[i]);
  }
  auto res = req->beginResponseStream("application/json");
  res->addHeader("Cache-Control", "no-store");
  serializeJson(doc, *res);
  req->send(res);
}
bool integer(JsonVariantConst v, int lo, int hi) {
  return v.is<int>() && v.as<int>() >= lo && v.as<int>() <= hi;
}
bool parseLook(JsonVariantConst j, Look &out) {
  out.count = j["fixtures"].size();
  if (!j["fixtures"].is<JsonArrayConst>() || !j["patch"].is<JsonArrayConst>() || out.count == 0 || out.count > Fixtures || j["patch"].size() != out.count ||
      !integer(j["fadeMs"], 0, 60000) || !j["cue"].is<const char *>() ||
      !j["scene"].is<const char *>())
    return false;
  bool used[Slots]{};
  for (size_t i = 0; i < out.count; i++) {
    auto lamp = j["fixtures"][i], f = j["patch"][i];
    if (!integer(lamp["rgb"], 0, 0xffffff) || !integer(lamp["level"], 0, 100) ||
        !integer(f["start"], 1, Slots) || !integer(f["count"], 3, Slots) ||
        !f["confirmed"].is<bool>() || !f["confirmed"].as<bool>())
      return false;
    const uint32_t rgb = lamp["rgb"];
    out.lights[i] = {uint8_t(rgb >> 16), uint8_t(rgb >> 8), uint8_t(rgb),
                     lamp["level"].as<uint8_t>()};
    auto &p = out.patch[i];
    p.first = f["start"];
    p.count = f["count"];
    if (p.first + p.count - 1 > Slots)
      return false;
    for (size_t k = p.first - 1; k < p.first - 1u + p.count; k++) {
      if (used[k])
        return false;
      used[k] = true;
    }
    if (!integer(f["red"], 1, p.count) || !integer(f["green"], 1, p.count) ||
        !integer(f["blue"], 1, p.count) || !integer(f["master"], 0, p.count))
      return false;
    p.r = f["red"];
    p.g = f["green"];
    p.b = f["blue"];
    p.master = f["master"];
    if (p.r == p.g || p.r == p.b || p.g == p.b || p.master == p.r ||
        p.master == p.g || p.master == p.b)
      return false;
    if (!f["fixed"].is<JsonObjectConst>())
      return false;
    for (JsonPairConst kv : f["fixed"].as<JsonObjectConst>()) {
      const char *key = kv.key().c_str();
      char *end = nullptr;
      long ch = strtol(key, &end, 10);
      if (String(ch) != key || *end || ch < 1 || ch > p.count || ch == p.r ||
          ch == p.g || ch == p.b || ch == p.master ||
          !integer(kv.value(), 0, 255))
        return false;
      out.fixed[p.first + ch - 2] = kv.value().as<uint8_t>();
    }
  }
  return true;
}
void put(AsyncWebServerRequest *req, JsonVariant &j, bool isBlackout) {
  if (!j["id"].is<const char *>() || !j["previous"].is<const char *>() ||
      !j["boot"].is<const char *>()) {
    req->send(400);
    return;
  }
  String id = j["id"].as<String>();
  if (!id.length() || id.length() > 96) {
    req->send(400);
    return;
  }
  if (j["boot"].as<String>() != boot) {
    req->send(409);
    return;
  }
  if (id == last) {
    status(req);
    return;
  }
  // An explicit blackout can follow either known state of the interrupted
  // request. Both predecessors become stale as soon as this blackout is
  // accepted.
  const bool supersedes = isBlackout && j["enabled"].is<bool>() &&
                          j["enabled"].as<bool>() && last.length() &&
                          j["supersedes"].is<const char *>() &&
                          j["supersedes"].as<String>() == last;
  if (j["previous"].as<String>() != last && !supersedes) {
    req->send(409);
    return;
  }
  if (isBlackout) {
    if (!j["enabled"].is<bool>() || (!j["enabled"].as<bool>() && !hasLook)) {
      req->send(422);
      return;
    }
    blackout = j["enabled"].as<bool>();
    duration = 0;
  } else {
    static Look next;
    next = Look{};
    if ((j["grandMaster"].isNull() == false && !integer(j["grandMaster"], 0, 100)) || !parseLook(j, next)) {
      req->send(422);
      return;
    }
    for (size_t i = 0; i < next.count; i++)
      source[i] = i < target.count ? current(i) : Light{};
    browserLook = false;
    target = next;
    grandMaster = j["grandMaster"] | 100;
    duration = j["fadeMs"];
    started = millis();
    hasLook = true;
    blackout = false;
    cue = j["cue"].as<String>();
    scene = j["scene"].as<String>();
  }
  lastAction = isBlackout ? (blackout ? "blackout" : "restore") : "output";
  last = id;
  status(req);
}

// Each frame uses one coherent snapshot. Only write bytes that fit in the UART
// FIFO.
uint8_t frame[Slots + 1]{};
void renderSlots(uint8_t *slots) {
  if (blackout) {
    memset(slots, 0, Slots);
    return;
  }
  if (browserLook) {
    if (slots != manual) memcpy(slots, manual, Slots);
    return;
  }
  memcpy(slots, target.fixed, Slots);
  for (size_t i = 0; i < target.count && hasLook; i++) {
    const auto &p = target.patch[i];
    auto l = current(i);
    uint8_t *fixture = slots + p.first - 1;
    int level = (l.level * grandMaster + 50) / 100;
    int scale = p.master ? 100 : level;
    fixture[p.r - 1] = l.r * scale / 100;
    fixture[p.g - 1] = l.g * scale / 100;
    fixture[p.b - 1] = l.b * scale / 100;
    if (p.master)
      fixture[p.master - 1] = 255 * level / 100;
  }
}
enum class Phase { Break, Mark, Data, Drain, Tail };
Phase phase = Phase::Tail;
uint32_t edge = 0;
size_t cursor = 0;
void tickDmx() {
  const uint32_t now = micros(), elapsed = now - edge;
  switch (phase) {
  case Phase::Tail:
    // FIFO empty can precede the final stop bits. Leave an entire slot plus
    // margin.
    if (elapsed < 60)
      return;
    U0C0 |= 1U << UCBRK;
    edge = now;
    phase = Phase::Break;
    return;
  case Phase::Break:
    if (elapsed < 120)
      return;
    U0C0 &= ~(1U << UCBRK);
    edge = micros();
    phase = Phase::Mark;
    return;
  case Phase::Mark:
    if (elapsed < 16)
      return;
    renderSlots(frame + 1);
    cursor = 0;
    phase = Phase::Data;
    return;
  case Phase::Data: {
    const size_t available = Serial.availableForWrite();
    const size_t length = std::min(available, sizeof(frame) - cursor);
    if (length)
      cursor += Serial.write(frame + cursor, length);
    if (cursor == sizeof(frame))
      phase = Phase::Drain;
    return;
  }
  case Phase::Drain:
    if (((U0S >> USTXC) & 0xff) == 0) {
      edge = now;
      phase = Phase::Tail;
    }
    return;
  }
}
bool numberParam(AsyncWebServerRequest *req, const char *key, bool post,
                 unsigned lo, unsigned hi, unsigned &out) {
  if (!req->hasParam(key, post)) return false;
  String value = req->getParam(key, post)->value();
  if (value.isEmpty() || value.length() > 3) return false;
  for (char c : value) if (c < '0' || c > '9') return false;
  out = value.toInt();
  return out >= lo && out <= hi;
}

void browserReply(AsyncWebServerRequest *req, unsigned first = 0) {
  JsonDocument doc;
  doc["boot"] = boot;
  doc["last"] = last;
  if (first) {
    uint8_t slots[Slots];
    renderSlots(slots);
    doc["first"] = first;
    auto values = doc["values"].to<JsonArray>();
    for (unsigned i = 0; i < 8; ++i) values.add(slots[first - 1 + i]);
  }
  auto res = req->beginResponseStream("application/json");
  res->addHeader("Cache-Control", "no-store");
  serializeJson(doc, *res);
  req->send(res);
}

void browserWrite(AsyncWebServerRequest *req, bool dark) {
  if (!req->hasParam("boot", true) || req->getParam("boot", true)->value() != boot ||
      !req->hasParam("previous", true) || req->getParam("previous", true)->value() != last) {
    req->send(409);
    return;
  }
  if (dark) {
    blackout = true;
  } else {
    unsigned channel, value;
    if (!numberParam(req, "channel", true, 1, Slots, channel) ||
        !numberParam(req, "value", true, 0, 255, value)) {
      req->send(400);
      return;
    }
    renderSlots(manual);
    manual[channel - 1] = value;
    browserLook = true;
    grandMaster = 100;
    hasLook = true;
    blackout = false;
    cue = scene = "";
    for (unsigned i = 0; i < target.count; ++i) {
      const auto &p = target.patch[i];
      const uint8_t *slot = manual + p.first - 1;
      target.lights[i] = {slot[p.r-1], slot[p.g-1], slot[p.b-1],
        uint8_t(p.master ? (slot[p.master-1] * 100 + 127) / 255 : 100)};
    }
  }
  last = "web-" + String(++browserRevision);
  lastAction = dark ? "blackout" : "output";
  duration = 0;
  browserReply(req);
}

void registerPut(const char *path, bool toggle) {
  auto handler = new AsyncCallbackJsonWebHandler(
      path, [toggle](AsyncWebServerRequest *r, JsonVariant &j) {
        put(r, j, toggle);
      });
  handler->setMethod(HTTP_PUT);
  handler->setMaxContentLength(12288);
  server.addHandler(handler);
}
} // namespace
void setup() {
  Serial.begin(250000, SERIAL_8N2, SERIAL_TX_ONLY);
  Serial.setDebugOutput(false);
  WiFi.persistent(false);
  WiFi.mode(WIFI_AP);
  WiFi.softAP("Church-DMX", STAGE_WIFI_PASSWORD);
  boot = String(ESP.random(), HEX) + String(ESP.random(), HEX);
  server.on("/api/status", HTTP_GET, status);
  for (unsigned i = 0; i < target.count; ++i)
    target.patch[i] = {uint16_t(1 + 3*i), 3, 1, 2, 3, 0};
  server.on("/", HTTP_GET, [](AsyncWebServerRequest *r) {
    r->send_P(200, "text/html", PAGE);
  });
  server.on("/api/channels", HTTP_GET, [](AsyncWebServerRequest *r) {
    unsigned first;
    if (numberParam(r, "first", false, 1, 505, first)) browserReply(r, first);
    else r->send(400);
  });
  server.on("/api/channel", HTTP_POST, [](AsyncWebServerRequest *r) { browserWrite(r, false); });
  server.on("/api/blackout", HTTP_POST, [](AsyncWebServerRequest *r) { browserWrite(r, true); });
  registerPut("/api/output", false);
  registerPut("/api/blackout", true);
  server.begin();
}
void loop() {
  tickDmx();
  yield();
}
