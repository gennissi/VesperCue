# VesperCue

VesperCue runs offline on iPhone, iPad or Android. Fixtures appear in audience order. New shows start with four example PARs. The two white Digitek front lights remain on their own controls.

## Rehearse on a Mac

From the repository root, with Flutter and Xcode installed:

```sh
cd app
flutter pub get
DMX_PHONE=$(xcrun simctl list devices available -j | python3 -c 'import json,sys; print(next(d["udid"] for ds in json.load(sys.stdin)["devices"].values() for d in ds if d["name"].startswith("iPhone")))')
xcrun simctl bootstatus "$DMX_PHONE" -b
flutter devices
flutter run -d "$DMX_PHONE"
```

These commands boot the first available iPhone simulator. Open Device Hub in Xcode 27 to view it. For Android, start an Android emulator or attach your phone, then run `flutter run` and select the Android device. To produce an installable debug APK, run `flutter build apk --debug` from `app/`.

1. Open **Live**. The Simulation badge and the coloured beams show the local rehearsal. The editable **Amazing Grace** demo opens on Intro.
2. Tap **Next cue** through Verse, Chorus and Closing. The destination cue name appears inside the button. Restart song returns to Intro. The fade duration controls transitions. Reduce Motion makes the visual preview immediate while preserving the controller fade.
3. Tap **Blackout** in the fixed Live header to interrupt a fade, even while a cue or Restore request is awaiting its reply. The status above Next cue shows when a command is being sent and which change the controller accepted. **Restore lights** at the bottom brings back the intended look, including the separate brightness of each PAR.
4. Choose **Outer pair**, then a preset or **Custom colour**. In the Live picker, tap a swatch, drag across the spectrum or move Shade to preview the colour immediately on the selected lights at their existing brightness. Tap **Apply colour** to keep it or close the picker to restore the previous colours. Brightness applies only to the selected fixtures. Tap a beam or its fixture label to select that PAR. The **Selected** bar shows the applied colour by name or hex code. **Mixed colours** shows the swatches when the selected fixtures differ. Tap the bar to reopen the picker.
5. Tap **Save as scene** to see each fixture’s colour and brightness. Tap a fixture to change its colour in the draft, enter a name, then tap **Save**. Open **Songs & scenes → Scenes** to compare the saved colour strips and recall a look. In **Songs**, expand a song and use **Add cue**. The saved-scene selector shows a colour swatch for each fixture beside each scene name. Each cue has its own name and can reuse any saved scene. The cue menu includes Edit, Move up, Move down and Remove. **Use for Live** selects a song for the next performance.
6. In **Setup**, tap a fixture to edit its name and patch. Profile offsets start at 1, a master of 0 means unused, and fixed channel values are optional. A fixture test sends 10% white to one PAR and zero brightness to the others. Recall a scene afterwards.

VesperCue always uses a dark appearance. On a full-width iPad the Live screen shows the cue list and fixture controls in two columns. Rotate to landscape to keep the stage beside the controls. Narrow windows use the phone layout.

[View the Save scene colour preview on iPhone](save-scene.png)

## RGB lighting effects

On iPad, tap **Effects** beside **Blackout** on Live. Choose a pattern under **Colour**, **Movement**, **Rhythm** or **Atmosphere**. Tap **Fixtures** to pick individual lights, a saved group or **First pair**. In both orientations the pattern browser sits beside colour, speed and brightness controls. Tap **Start effect** in the bottom bar. For two LP007s, select only the fixtures patched to d001 and d004. Try **Colour swap** with red and blue. The selected fixtures exchange colours on each step. The speed control sets steps per minute. Effect brightness works together with the grand master.

Use **Favourites → Save current look** to store an effect with its colours, speed and brightness on this device. Recall it from the same menu for the currently selected fixtures. Use the double arrow between colour controls to swap A and B.

Use a wash or crossfade for a broad colour change, a chase or marquee to move a pattern across the rig, or breathe, twinkle and candle flicker for intensity changes. **Flash** alternates on and off. Try **Simulation** to see the pattern first. **Stop and hold** ends the sequence on the last commanded look. **Blackout** stops playback and darkens the rig. Leaving Effects or backgrounding the app ends the sequence. Recall a scene to return to its saved look.

## Service rehearsal

1. In **Songs & scenes → Service setlist**, add the songs for this service, arrange them with the arrows and save. Use **Use for Live** on the opening song. Show backup includes the setlist order.
2. Open **Setup → Guided fixture check**. Tap **Identify at 10% white**, watch the stage, and mark **Seen** or **Needs attention**. Each mark blacks out the controller. If the grand master is at zero, raise it before checking. Review the results before closing. Recall a cue to resume the show.
3. Open **Live** and tap **Performance mode** in the current cue card to enter **Performance mode**. It keeps the device awake and provides cue, blackout and restore controls. At the last cue of a song, tap the named **Start next song** button when ready. Use the unlock icon and confirm to return to editing.
4. For a recovery rehearsal, interrupt a fade with **Blackout**, tap **Restore lights**, and note the cue and light colour. Briefly disconnect the iPad from Wi-Fi, rejoin **Church-DMX**, then tap **Reconnect** if needed. Check that the lamp held its look and the active cue stayed the same.

## Show controls and backup

- In **Setup → Show backup**, use **Export show** to save a JSON file in Files. Copy it to a second iPad and use **Import show** in Simulation. Check the counts before confirming replacement. The file includes fixture addresses and profiles, groups, scenes, songs, cue order, beat settings and fade duration. Live output and controller credentials are outside the show file. Imports open blacked out in rehearsal.
- In **Setup → Fixture groups**, tap **New group**, name it, and select its fixtures. The group appears alongside All and Individual on Live. Tap its name in Setup to edit or delete it.
- In **Live → Fixture controls**, release the **Grand master** slider to set overall intensity. Firmware 1.4 applies it across native cues and blackout/restore. Fixture brightness values stored in scenes remain intact, even at 0%. Safari channel edits use direct DMX values.
- **Previous cue** appears above the main cue button after the first cue. It recalls the preceding cue with the configured fade duration.

## Play scenes without lights

On **Live**, tap **Play song preview** to watch the selected song from the first cue. To play one saved look, open **Songs & scenes → Scenes** and tap **Play** beside its name. Each cue fades for the current fade duration and holds for three seconds. The player includes pause, resume and replay, plus previous and next for songs with multiple cues. Closing it returns to the original output and cue. The player runs locally, including when the controller is disconnected.

[Watch the four-cue demo recorded in the Android app](offline-scene-playback.mp4)

## Sync lights to live music

Open **Live → Music sync**, choose how many beats to wait between cues, then tap **Start listening** and allow microphone access. Try **4 beats** for one cue change per four detected beats. The input meter shows what the microphone hears. The song loops back to its first cue after the last. Cue changes use your fade duration.

For a soundcheck, select **Listen only → Microphone → Start listening**. Adjust sensitivity until the beat light follows the band and the estimated BPM settles. Select **Run an effect** to drive a lighting pattern while keeping the song on its current cue. The default is a red/blue swap on the first two patched fixtures at 40% brightness, once per two detected beats. Stop playback to change fixture selection.

For music without a clear drumbeat, stop listening, select **Tap tempo**, tap **Tap the beat** at least twice, then press **Start tempo**. **Hold** freezes lighting output while the beat source continues. **Resume** starts counting a fresh group of beats.

Use **Simulation** to rehearse with only the device microphone and stage monitor. In controller mode the same cues go to the configured lights. **Stop listening** leaves the current look in place. Blackout, leaving Music sync, and backgrounding the app stop listening. Audio is processed on the device and is never saved.

## Flutter checks

Run these in `app/`:

```sh
flutter analyze
flutter test
flutter test integration_test/rehearsal_test.dart -d "$(xcrun simctl list devices booted -j | python3 -c 'import json,sys; print(next(d["udid"] for ds in json.load(sys.stdin)["devices"].values() for d in ds if d["name"].startswith("iPhone")))')"
```

The device test uses a separate preferences namespace. It runs the four demo cues, checks blackout/restore, saves an outer-pair look, reloads native preferences into a fresh desk and recalls the look from the scene library.

## ESP8266 firmware

Set up the private Wi-Fi header using [Building from source](building.md) before compiling. The supplied PlatformIO environment targets **NodeMCU 1.0 / ESP-12E**. Confirm your actual board and flash size before upload. Firmware 1.4 drives UART0 TX on GPIO1 at 250 kbit/s, 8N2. On the tested TTL485-V2.0, NodeMCU TX connects to module RXD. Keep the working DMX cable polarity and common. Leave module TXD disconnected.

From the repository root:

```sh
python3 -m venv .venv-dmx
.venv-dmx/bin/python -m pip install platformio
.venv-dmx/bin/pio run -d firmware
.venv-dmx/bin/pio device list
```

With your identified board connected by USB, select its actual port and upload:

```sh
read "DMX_PORT?ESP8266 serial port (from the device list): "
.venv-dmx/bin/pio run -d firmware -t upload --upload-port "$DMX_PORT"
```

The access point is **Church-DMX** at **192.168.4.1**. Set your own password in the ignored local header as described in [Building from source](building.md). Rebuild and upload after changing it. Join the access point manually on the phone. Allow the iOS local-network prompt. The iOS plist includes the usage description and local networking exception.

The controller starts blacked out. Switch off Simulation mode in Setup to connect. The built-in three-channel LP007 RGB profile is ready for cues. Confirm custom channel mappings in the fixture editor. A single lamp at d001 can use the first slot. The other three addresses can be left unused. **Activate cue** explicitly loads the first look. Controller status and the stage preview describe commanded output. One-way DMX provides no acknowledgement from each lamp.

### LP007 live setup

To change the rig size, turn on **Simulation** and open **Setup → Fixture patch**. **Add fixture** assigns the first available block of three DMX channels. Tap the fixture to edit its name, address or channel mapping. Set the physical light to the displayed address. New fixtures start at zero brightness in existing scenes. **Remove last fixture** removes its entry from all scenes after confirmation. Keep between one and sixteen fixtures in the 512-channel universe. Switch off Simulation and send a cue to apply the resized patch. Firmware 1.2 supports the original four-slot configuration.

Use lowercase **d001** on the first LP007 for three-channel RGB. For four LP007 fixtures, assign **d001, d004, d007 and d010** in audience order. In **Setup → Fixture patch**, use the corresponding start address, channel count **3**, red **1**, green **2**, blue **3**, master **0**, and no fixed channels. Confirm each configured profile against its fixture chart. Use the actual chart for any other model.

Join **Church-DMX** on the iPad. Open **http://192.168.4.1/api/status** and check that **firmware** reads **1.4**. The root page still provides the Safari sliders. In VesperCue, enter **192.168.4.1** in Setup, switch off Simulation, and allow Local Network access. With the controller initially blacked out, use **Live → Activate cue**. Check **Blackout** and **Restore lights** on one lamp before advancing through scenes or using **Music sync**. Pressing a Safari slider takes manual control. Reload the Safari channels after a native cue change to pick up the latest controller state.

## Local API check

Join the controller Wi-Fi on your Mac. These commands use `curl`, `jq` and `uuidgen`. First read the boot session, last accepted command, cue, current values and target values:

```sh
DMX_URL=http://192.168.4.1/api
curl -fsS "$DMX_URL/status" | jq .
```

During a bench test with an active scene, request blackout and repeat the identical request. Both responses should report the same command ID and blackout state.

```sh
DMX_STATE=$(curl -fsS "$DMX_URL/status")
DMX_OFF=$(jq -nc --argjson s "$DMX_STATE" --arg id "$(uuidgen)" '{boot:$s.boot,previous:$s.last,id:$id,enabled:true}')
curl -fsS -X PUT -H 'Content-Type: application/json' -d "$DMX_OFF" "$DMX_URL/blackout" | jq .
curl -fsS -X PUT -H 'Content-Type: application/json' -d "$DMX_OFF" "$DMX_URL/blackout" | jq .
DMX_STATE=$(curl -fsS "$DMX_URL/status")
DMX_ON=$(jq -nc --argjson s "$DMX_STATE" --arg id "$(uuidgen)" '{boot:$s.boot,previous:$s.last,id:$id,enabled:false}')
curl -fsS -X PUT -H 'Content-Type: application/json' -d "$DMX_ON" "$DMX_URL/blackout" | jq .
```

`PUT /api/output` takes the same `boot`, `previous` and unique `id`, plus `cue`, `scene`, `fadeMs`, 1–16 `fixtures` and an equal number of verified `patch` entries. Each fixture contains `rgb` (packed 24-bit integer) and `level` (0–100). The patch contains `name`, `start`, `count`, `red`, `green`, `blue`, `master`, `fixed` (offset-to-value object) and `confirmed`. Use the app to generate output with your verified profile. A duplicate latest command returns status. An older command or wrong boot session returns HTTP 409. After any interruption the app reads status before sending another action.

Firmware 1.1 reports the last accepted action in `lastAction` (`output`, `blackout` or `restore`) alongside the command ID. A priority blackout can include `supersedes`, the ID of the phone’s interrupted request. The controller accepts that blackout if either `previous` or `supersedes` matches its last accepted ID in the same boot session. A delayed cue or duplicate blackout cannot undo a subsequent Restore. With firmware 1.0, the app can retry blackout once after verifying that the interrupted command was accepted.

## Acceptance results

- The iPhone 17 Pro Max and iPad A16 simulators completed the rehearsal, blackout, restore, and scene recall flow.
- On a Pixel 10 Pro emulator running Android 17, the debug APK saved an outer-pair amber scene. After switching cues, force-stopping the process, launching a new process and recalling the scene through the library, all four RGB and brightness values matched. Blackout and Restore also displayed their acknowledgements.
- Automated tests exercise both request arrival orders, a delayed status read, lost replies, legacy firmware conflict recovery, and priority blackout over local HTTP. The ESP8266 firmware builds for `nodemcuv2`.

## Physical verification still required

- The operator confirmed a red LP007 response from the starter firmware through the TTL485-V2.0 after correcting cable polarity. Supply and logic-level ratings still require module documentation.
- Check break, mark-after-break and 250 kbit/s 8N2 timing at the differential output with the actual adapter. Check frame continuity with Wi-Fi traffic and after phone disconnection.
- Verify the Gesto DMX IN/OUT connectors and obtain the chart for the selected fixture mode. The generic three-channel RGB simulation profile supplies no evidence about the Gesto channel order, dimmer, operating mode or strobe values.
- With the correct wiring and profile, test one PAR at low brightness. Confirm red, green, blue and dimming independently. Then daisy-chain the four fixtures using non-overlapping addresses. Use the four individual tests to verify audience-left to audience-right order.
- On the physical setup, check blackout during a fade, restoration of individual levels, hold on phone Wi-Fi loss and blackout on controller reboot.
