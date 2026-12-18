# Nbot AI

Your personal task and finance assistant: an Android app (Flutter) with a FastAPI backend.

**নতুন? বাংলায় শুরু থেকে শেখার গাইড:** [docs/bn-guide.md](docs/bn-guide.md)

| Folder | What it is |
| --- | --- |
| `mobile/` | Flutter app (Android) |
| `backend/` | FastAPI server |

## Status

All 7 MVP steps done. **Install on a phone:** download `nbot-ai.apk` from [Releases](../../releases/latest), then follow [docs/lessons/step5-7-bn.md](docs/lessons/step5-7-bn.md) section 4.

- Step 1: app skeleton with 5 tabs, light/dark theme, English/Bengali switch, backend health check
- Step 2: PostgreSQL database (6 tables, 15 built-in categories in English and Bengali), sign up, sign in, sign out; the token is kept in Android secure storage
- Step 3: Tasks: add, list (To do / Done), edit, tick off and delete tasks with priority and due date. Lesson: [docs/lessons/step3-tasks-bn.md](docs/lessons/step3-tasks-bn.md)
- Step 4: Finance: expenses and income by category, month switcher, monthly totals computed by the database, monthly budgets per category with progress. Lesson: [docs/lessons/step4-finance-bn.md](docs/lessons/step4-finance-bn.md)
- Step 5: Home shows today's tasks and this month's money; Insights shows spending by category and income vs expense for the last 6 months (`GET /transactions/trend`)
- Step 6: AI Assistant (Google Gemini by default, free tier; or Claude with `AI_PROVIDER=anthropic`): answers from your real data through read-only tools, and suggests new expenses or tasks as cards you confirm before anything is saved. Needs `GEMINI_API_KEY` (or `ANTHROPIC_API_KEY`)
- Step 7: the server address can be changed inside the app; GitHub Actions builds a release APK on every push to `mobile/` ([.github/workflows/apk.yml](.github/workflows/apk.yml))

Lesson for steps 5 to 7: [docs/lessons/step5-7-bn.md](docs/lessons/step5-7-bn.md)

## Run it on Windows

You need Flutter, Android Studio (with an emulator), Python 3.12 and PostgreSQL installed. Check with `flutter doctor` and `py -3.12 --version`.

### 0. Create the database (once)

Install PostgreSQL 17 from https://www.postgresql.org/download/windows/ and remember the password you set for the `postgres` user.
Open **SQL Shell (psql)** from the Start menu, press Enter for the defaults, type that password, then run:

```sql
CREATE USER nbot WITH PASSWORD 'nbot';
CREATE DATABASE nbot OWNER nbot;
```

(`nbot` / `nbot` is fine on your own PC. Use a strong password anywhere else and put it in `DATABASE_URL`.)

### 1. Start the backend

Open PowerShell in the project folder:

```powershell
cd backend
py -3.12 -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements-dev.txt
copy .env.example .env
alembic upgrade head
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Open `.env` in a text editor and set `JWT_SECRET` to a random value
(`py -3.12 -c "import secrets; print(secrets.token_urlsafe(48))"` prints one).
`alembic upgrade head` creates the tables; run it again whenever a later step adds a migration.

If PowerShell refuses to run `Activate.ps1`, run this once:
`Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`

Open http://localhost:8000/api/v1/health in your browser. You should see `{"status":"ok","database":"ok",...}`. If `database` is not ok, check `DATABASE_URL` in `.env`.
The interactive API docs are at http://localhost:8000/docs.

### 2. Run the app

**Easiest: in Chrome** (no Android Studio needed): `cd mobile`, `flutter pub get`, `flutter run -d chrome`. By default the app uses the online server https://nbot-ai-api.onrender.com. To use the server on your PC instead, add `--dart-define-from-file=env/local-chrome.json` (see `mobile/env/README.md`). Press F12 and Ctrl+Shift+M in Chrome to see it at phone size.

**Real phone over USB:** `adb reverse tcp:8000 tcp:8000`, then `flutter run --dart-define-from-file=env/phone.json`. See [docs/bn-guide.md](docs/bn-guide.md) section 4.5 for setting up the Android SDK without Android Studio.

**Android emulator:**

Start your Android emulator from Android Studio (Device Manager), then in a second PowerShell window:

```powershell
cd mobile
flutter pub get
flutter run --dart-define-from-file=env/dev.json
```

Set `OWNER_KEY` in `backend/.env` (12+ characters) for a local server. The app shows a one-time setup screen: enter that key and it opens on Home with "Hello, your name" and a green "Server connected" dot. Close and reopen the app: it remembers the key.

### 3. Run the tests

```powershell
cd backend
pytest -q

cd ..\mobile
flutter analyze
flutter test
```

### Using a real phone (the APK)

1. Start the backend with `--host 0.0.0.0` (as above) and allow Python through Windows Firewall (Private networks).
2. Find your PC's IP with `ipconfig` (Wi-Fi, IPv4 Address), e.g. `192.168.0.105`. The phone must be on the same Wi-Fi.
3. Install `nbot-ai.apk` from [Releases](../../releases/latest) (allow installing from your browser when Android asks).
4. In the app, tap **Server address** under the sign-in form and enter `http://192.168.0.105:8000`.

The app uses plain `http://` on your home network (`usesCleartextTraffic` in `AndroidManifest.xml`). Don't use it on public Wi-Fi; switch to `https://` when the server is hosted.

### Single-owner mode (no sign-up, no password)

Set `OWNER_KEY` (12+ characters) on the server. The app asks for it once on first launch, keeps it in secure storage and renews its token with it silently. While `OWNER_KEY` is set, sign-up is closed; the oldest existing account (or a new one) is the owner. Ten wrong keys in 15 minutes lock key entry for 15 minutes. Guide: [docs/owner-mode-bn.md](docs/owner-mode-bn.md).

### Online server (Render + Neon)

`render.yaml` deploys the backend to Render's free plan (Singapore) with a Neon Postgres database: migrations run on every start, secrets (`DATABASE_URL`, `JWT_SECRET`, `GEMINI_API_KEY`) live only in Render's environment, and `/api/v1/health` is the health check. Step-by-step Bengali guide: [docs/deploy-render-neon-bn.md](docs/deploy-render-neon-bn.md). The free server sleeps after 15 idle minutes and takes about a minute to wake, so the app waits up to 75 seconds per request.

### AI assistant

Fastest: Groq (`AI_PROVIDER=auto` or `groq`, `GROQ_API_KEY` from https://console.groq.com/keys, `GROQ_MODEL=openai/gpt-oss-120b`), with Gemini as the backup when Groq is busy or out of quota. Guide: [docs/groq-bn.md](docs/groq-bn.md). Simple money messages ("add 50 taka cng") are understood by the server itself with no AI at all. Otherwise: Google Gemini (`AI_PROVIDER=gemini`, `GEMINI_MODEL=gemini-3.6-flash`) with a free key from https://aistudio.google.com. Free-tier limits apply, and Google may use free-tier prompts to improve its products. Guide: [docs/free-ai-gemini-bn.md](docs/free-ai-gemini-bn.md). For Claude (paid): `AI_PROVIDER=anthropic` plus `ANTHROPIC_API_KEY`; server-side refusal fallbacks are enabled there. Without a key everything else works and the assistant tab explains what is missing.
