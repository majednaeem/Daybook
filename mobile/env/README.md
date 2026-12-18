# Which file to use

Without any file the app talks to the online server, https://nbot-ai-api.onrender.com.
Use a file only when you run the server on your own PC.

| Where the app runs | Server | Command |
| --- | --- | --- |
| Chrome on your PC | online (Render) | `flutter run -d chrome` |
| Chrome on your PC | your PC | `flutter run -d chrome --dart-define-from-file=env/local-chrome.json` |
| Real phone over USB | your PC | `adb reverse tcp:8000 tcp:8000` then `flutter run --dart-define-from-file=env/phone.json` |
| Android emulator | your PC | `flutter run --dart-define-from-file=env/dev.json` |
