// Arduino Uno R3 (ATmega328P), hardware UART TX on D1.
// For an auto-direction RS485 adapter with a 5 V-compatible logic input.
// LP007 in d001 (3-channel RGB): channel 1 red, channels 2 and 3 off.
void setup() {
  Serial.begin(250000, SERIAL_8N2);
}

void loop() {
  // At 80 kbaud the start bit plus eight zero bits hold TX low for 112.5 us.
  Serial.end();
  Serial.begin(80000, SERIAL_8N2);
  Serial.write((uint8_t)0);
  Serial.flush();
  delayMicroseconds(16);

  Serial.end();
  Serial.begin(250000, SERIAL_8N2);
  Serial.write((uint8_t)0);  // DMX start code
  for (int channel = 1; channel <= 512; ++channel) {
    Serial.write((uint8_t)(channel == 1 ? 50 : 0));
  }
  Serial.flush();
  delay(17);
}
