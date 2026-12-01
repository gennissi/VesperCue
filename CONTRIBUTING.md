# Contributing

Reproduce lighting and cue changes in Simulation first. From `app/`, run `flutter analyze` and `flutter test`. For firmware changes, follow the [build guide](docs/building.md) and run `pio run -d firmware`.

Include the affected screen or endpoint, reproduction steps and the tests you ran in your pull request. For a hardware issue, include the board, firmware version, fixture model, DMX mode and start address. Describe the visible lamp response separately from the controller acknowledgement.
