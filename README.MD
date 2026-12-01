# VesperCue

VesperCue is an offline lighting desk for iPad, iPhone and Android. Rehearse with simulated lights, or drive one DMX universe from a NodeMCU ESP8266 over its own Wi-Fi network. The app supports 1–16 RGB fixtures, named groups, scene and song playback, 29 lighting patterns, microphone beat detection, a grand master and priority blackout.

![VesperCue live console on iPad](docs/ipad-live-console.png)

## Try a two-light show

From the repository root, use Flutter 3.47.4 or a compatible SDK with Dart 3.13 or later.

```sh
cd app
flutter pub get
flutter devices
flutter run
```

Leave **Simulation** enabled. Copy [Two-light rehearsal](samples/two-light-rehearsal.json) to the device, open **Setup → Show backup → Import show**, and choose the file. Import replaces the current show, so export it first if you want to keep it. Open **Songs & scenes** to preview the looks, or use **Live → Effects → Fixtures → First pair** to try a pattern.

## Guides and examples

- [Build the app and controller](docs/building.md) covers device signing, firmware configuration and tests.
- [Operator guide](docs/operator-guide.md) covers wiring, fixture mapping, music sync, recovery and the controller API.
- [Sample shows](samples/README.md) includes a two-light rehearsal and a four-light service setlist.
- [Arduino Uno fixed-red diagnostic](diagnostics/UnoFixedRed/UnoFixedRed.ino) helps check one LP007 at d001 before moving to Wi-Fi control.
- [Contributing](CONTRIBUTING.md) explains how to test a change and report hardware results.

## License

Project code and sample shows use the [MIT License](LICENSE). The bundled Barlow font uses the [SIL Open Font License](app/assets/fonts/OFL.txt). Dependencies retain their respective licenses.
