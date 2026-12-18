# Nbot AI

Your personal task and finance assistant: an Android app (Flutter) with a FastAPI backend.

| Folder | What it is |
| --- | --- |
| `mobile/` | Flutter app (Android) |
| `backend/` | FastAPI server |

## Status

Step 1 of 7 done: app skeleton with 5 tabs, light/dark theme, English/Bengali switch, and a backend health check.

## Run it on Windows

You need Flutter, Android Studio (with an emulator) and Python 3.12 installed. Check with `flutter doctor` and `py -3.12 --version`.

### 1. Start the backend

Open PowerShell in the project folder:

```powershell
cd backend
py -3.12 -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements-dev.txt
copy .env.example .env
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

If PowerShell refuses to run `Activate.ps1`, run this once:
`Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`

Open http://localhost:8000/api/v1/health in your browser. You should see `{"status":"ok",...}`.
The interactive API docs are at http://localhost:8000/docs.

### 2. Run the app

Start your Android emulator from Android Studio (Device Manager), then in a second PowerShell window:

```powershell
cd mobile
flutter pub get
flutter run --dart-define-from-file=env/dev.json
```

The Home tab should show a green dot and "Server connected". Stop the backend and tap Retry to see the "Server not reachable" state.

### 3. Run the tests

```powershell
cd backend
pytest -q

cd ..\mobile
flutter analyze
flutter test
```

### Using a real phone

The emulator reaches your PC at `10.0.2.2`. For a phone on the same Wi-Fi, find your PC's IP with `ipconfig` and run:

```powershell
flutter run --dart-define=API_BASE_URL=http://YOUR_PC_IP:8000
```

Allow Python through Windows Firewall when asked.
