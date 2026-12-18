# Which file to use

| Where the app runs | Command |
| --- | --- |
| Chrome on your PC | `flutter run -d chrome` (no file needed) |
| Real phone over USB | `adb reverse tcp:8000 tcp:8000` then `flutter run --dart-define-from-file=env/phone.json` |
| Android emulator | `flutter run --dart-define-from-file=env/dev.json` |
