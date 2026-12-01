# Building from source

## Flutter app

Install Flutter and the toolchain for your target, then run `flutter doctor`. The app was tested with Flutter 3.47.4. From `app/`, run `flutter pub get`, `flutter analyze` and `flutter test`. Run `flutter run -d DEVICE_ID` using a device listed by `flutter devices`. Simulation works without an ESP8266.

For a physical iPad or iPhone, open `ios/Runner.xcworkspace` after CocoaPods installation and choose your Apple development team. You can also create the ignored `ios/Flutter/LocalSigning.xcconfig` with `DEVELOPMENT_TEAM = YOUR_TEAM_ID`. Use a bundle identifier registered to your own team when distributing a fork. Connect and unlock the device before running. For Android, install the Android SDK and run on an emulator or USB-connected device.

## ESP8266 firmware

Use PlatformIO Core with the supplied `nodemcuv2` environment. From the repository root, generate a private access-point password once. The command creates a new header and refuses to overwrite an existing one.

```sh
python3 - <<'PY'
from pathlib import Path
import secrets
path = Path('firmware/include/wifi_private.h')
path.parent.mkdir(parents=True, exist_ok=True)
password = secrets.token_urlsafe(18)
with path.open('x') as header:
    header.write(f'#pragma once\n#define STAGE_WIFI_PASSWORD "{password}"\n')
print('Church-DMX password:', password)
PY
pio run -d firmware
pio device list
```

Upload to the identified ESP8266 with `pio run -d firmware -t upload --upload-port PORT`. Upload restarts the controller in blackout. Join **Church-DMX** with your generated password and open `http://192.168.4.1/api/status`. Use the wiring and single-light checks in the [operator guide](operator-guide.md) before connecting the full rig.
