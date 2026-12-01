# Original project brief

Build an offline church stage-light controller with a Flutter mobile app and ESP8266 firmware.

The operator is a church volunteer using an iPhone during a live dance. They need to rehearse a song, save lighting scenes, and tap one large Next Cue button during the performance. The church has four Gesto 60-LED RGB PAR lights across a 20-foot stage and two separately controlled Digitek 150W white front lights. The app controls the four Gesto PARs only.

Use Flutter for iOS and Android, prioritising the iPhone layout. Use the Arduino framework for the ESP8266. Inspect the existing repository first and reuse its conventions. For an empty repository, organise the project into app/, firmware/, and docs/.

Phase 1 — Build a simulator and define the fixture profile

1. Implement a simulated controller first so I can run the Flutter app and rehearse scenes before connecting hardware. Clearly label simulation mode.
2. Represent each PAR with a name, DMX start address, and fixture profile. Default names are Left Outer, Left Inner, Right Inner, and Right Outer, from the audience’s perspective.
3. Make the channel count and RGB, master dimmer, and any required operating-mode channels configurable. Validate that addresses stay within DMX channels 1–512 and fixture ranges do not overlap.
4. The exact Gesto channel chart is unverified. Ship a generic RGB simulation profile. Require an explicitly configured profile before live output. Do not guess the Gesto channel mapping, strobe values, or operating mode.

Phase 2 — Build the Flutter app

Create three screens.

• Live: Show controller connection status, current scene, next cue, and four fixture selectors. Support All, Inner Pair, Outer Pair, and Individual. Add a colour picker, lavender/blue/warm amber presets, group brightness, and fade duration. Keep Next Cue large enough to tap while watching the stage. Place Blackout away from Next Cue. While blackout is active, show a prominent Restore button.
• Songs & Scenes: Save a scene containing the colour and brightness of each PAR. Create songs, add scenes as cues, name cues, reorder them, and select a song for performance. Allow the same scene to appear more than once in a song. Example cues are Intro, Verse, Chorus, and Closing.
• Setup: Configure controller address, fixture names, DMX addresses, and channel mappings. Include simulation mode and a low-brightness “Test this fixture” action so I can verify the physical left-to-right order.

Store songs, scenes, and settings locally on the phone. Include one editable demo song. The app must work without internet, cloud accounts, or Blynk.

Phase 3 — Implement the ESP8266 controller

1. Create a password-protected Wi-Fi access point named Church-DMX. Use 192.168.4.1 as the default controller address. Document how to change the Wi-Fi password.
2. Use the same local API contract for the simulator and the ESP8266:
   GET /api/status — return controller identity, firmware version, active scene or cue, blackout state, current fixture values, and last accepted command ID.
   PUT /api/output — accept the complete target state for all four fixtures, fade duration, and a command ID.
   PUT /api/blackout — accept an explicit enabled/disabled value and command ID. Retrying a request must never toggle blackout twice.
3. Let the app resolve “Next Cue” into a specific cue and target state before sending. Duplicate requests must not advance a song twice or restart a fade. After reconnection, read controller status before accepting the next live action.
4. Generate continuous DMX frames on the ESP8266. Run fades on the controller so an in-progress fade can finish if the phone disconnects. Keep network handling and fades non-blocking.
5. On Wi-Fi loss, hold the last commanded output. On controller reboot, start blacked out until the operator explicitly activates a scene. Restore should recover the pre-blackout scene, including individual brightness levels.
6. Display acknowledgements as controller status. Standard one-way DMX does not confirm that each physical lamp received a command.

Phase 4 — Verify the actual hardware

The existing ESP8266 uses a red TTL-to-RS485 board with a four-pin header labelled VCC, TXD, RXD, GND and screw terminals labelled GND, D−/B, D+/A. It has no exposed DE or /RE pins. Do not copy the wiring for a different MAX3485 breakout.

Before finalising the live wiring guide, verify the board’s supply voltage, TTL input direction, and ability to transmit DMX timing, including break and mark-after-break. Verify the Gesto fixture’s physical DMX IN/OUT ports and channel chart. Record unresolved items explicitly. App and simulator development can proceed while these checks are pending.

Test one PAR first. Use a fixed, low-brightness colour to verify RGB order and dimming. Then daisy-chain all four, give each a non-overlapping address, and test each fixture individually. The two Digitek front lights remain independently controlled.

Phase 5 — Acceptance and handover

• I can launch the app in simulation mode and run a complete demo song without hardware.
• I can change only the two outer lights, save the result as a scene, and recall it after restarting the app.
• A repeated request, accidental double tap, or Wi-Fi reconnect does not skip a cue.
• Blackout overrides an active fade immediately. Restore brings back the saved lighting state.
• Pair selection, fixture mapping, cue order, and blackout/restore have focused automated tests.
• Provide exact commands for launching Flutter, building and uploading firmware, and testing the local API from my Mac. Include the iOS local-network permission configuration.
• Report which tests were run and distinguish simulator results from checks that require my physical lights.

Start by implementing a working end-to-end simulation: open the demo song, tap Next Cue, see all four simulated PARs change, then test Blackout and Restore. Continue from that working version into firmware and live integration.
## Running the application

See the [VesperCue operator guide](docs/operator-guide.md) for launch commands, simulation controls, firmware setup, local API checks and pending hardware verification.
