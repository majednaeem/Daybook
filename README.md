<p align="center">
  <img src="docs/logo.png" alt="DayBook" width="300">
</p>

<p align="center">
  <b>Your tasks and your money, in one place.</b><br>
  A personal Android app with an AI helper that understands plain English and Bengali.
</p>

<p align="center">
  <a href="../../releases/latest"><img alt="Download APK" src="https://img.shields.io/badge/Download-Android%20APK-17924A?style=for-the-badge&logo=android&logoColor=white"></a>
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white">
  <img alt="FastAPI" src="https://img.shields.io/badge/FastAPI-009688?style=for-the-badge&logo=fastapi&logoColor=white">
  <img alt="PostgreSQL" src="https://img.shields.io/badge/PostgreSQL-4169E1?style=for-the-badge&logo=postgresql&logoColor=white">
</p>

---

## Screenshots

<p align="center">
  <img src="docs/screenshots/home.png" width="19%" alt="Home">
  <img src="docs/screenshots/tasks.png" width="19%" alt="Tasks">
  <img src="docs/screenshots/add.png" width="19%" alt="Quick add">
  <img src="docs/screenshots/money.png" width="19%" alt="Money">
  <img src="docs/screenshots/ai.png" width="19%" alt="DayBook AI">
</p>

<p align="center"><sub>Home · Tasks · Quick add · Money · DayBook AI</sub></p>

## Features

| | |
| --- | --- |
| 🏠 **Home at a glance** | What's left this month, income vs expense, and today's tasks on one screen. |
| ✅ **Tasks** | Priorities, due dates, a "most urgent" card, and To do / Done lists. |
| ⏰ **Reminders** | Pick a time for any task and your phone shows a notification right on time, even when the app is closed. |
| 💸 **Money** | Expenses and income by category, a spending ring, search, filters and a month switcher. |
| 🎯 **Budgets** | Monthly limits per category that turn red when you go over. |
| ⚡ **Quick add** | One + button: a keypad for expenses and income, or a new task with a reminder. |
| ✨ **DayBook AI** | Ask "How much did I spend on food?" or say "add 50 taka CNG". It answers from your real data and only saves after you tap **Save**. |
| 🌐 **English and Bengali** | Switch the language at any time from the account menu. |
| 🎨 **Dark green look** | A near-black theme with lime accents that stays the same whatever your phone's light or dark setting. |
| 🔒 **Just for you** | Single-owner mode: one private access key, no sign-up and no passwords. |

## Download

1. Open the [latest release](../../releases/latest) on your phone and download **`daybook.apk`**.
2. Open the file and allow installing from your browser when Android asks.
3. Enter your access key (the `OWNER_KEY` set on the server) once. The app remembers it.
4. Set your name from the round letter button at the top right → **Your name**.
5. Allow notifications when asked, so task reminders can ring.

> The APK is signed with a build key. If an older build is already installed and the update fails, uninstall the old app first.

## How it works

```
 Android app (Flutter)  ──HTTPS──▶  DayBook API (FastAPI on Render)  ──▶  PostgreSQL (Neon)
                                            │
                                            └──▶  AI provider (Groq, Gemini or Claude)
```

- **App:** Flutter, Material 3, a custom dark theme with lime accents and the Poppins font, local notifications for reminders.
- **Server:** FastAPI, SQLAlchemy 2, Alembic migrations, money stored as exact decimals.
- **AI:** the model can only read your data through read-only tools. New expenses and tasks come back as cards you confirm, so nothing is saved without your tap, and the AI never makes up numbers. Simple money messages are understood by the server itself, with no AI call at all.

| Folder | What it is |
| --- | --- |
| `mobile/` | The Flutter app |
| `backend/` | The FastAPI server and its tests |
| `docs/` | Guides and screenshots |
| `.github/workflows/` | Tests, the APK build, and a keep-awake ping for the free server |

## Run your own server (free)

`render.yaml` deploys the backend to Render's free plan with a free Neon Postgres database. Migrations run on every start, and `/api/v1/health` is the health check.

Set these in the Render dashboard under **Environment**. Never commit them to the repository.

| Variable | What it is |
| --- | --- |
| `DATABASE_URL` | Your Neon connection string |
| `JWT_SECRET` | A long random value |
| `OWNER_KEY` | Your private access key (12+ characters) |
| `AI_PROVIDER` | `auto` (Groq if its key is set, otherwise Gemini), `groq`, `gemini` or `anthropic` |
| `GROQ_API_KEY` | Free key from [console.groq.com](https://console.groq.com/keys). Fastest option |
| `GEMINI_API_KEY` | Free key from [Google AI Studio](https://aistudio.google.com). Used as the backup |
| `ANTHROPIC_API_KEY` | Optional, for Claude (paid) |

The free Render server sleeps after 15 idle minutes. A GitHub Actions job pings it every 10 minutes to keep it awake, and the app waits up to 75 seconds if it is still starting.

## Develop locally

**Backend** (Python 3.12 and PostgreSQL):

```bash
cd backend
python -m venv .venv && source .venv/bin/activate   # Windows: .venv\Scripts\Activate.ps1
pip install -r requirements-dev.txt
cp .env.example .env        # then set JWT_SECRET and OWNER_KEY
alembic upgrade head
uvicorn app.main:app --reload --port 8000
```

API docs: http://localhost:8000/docs

**App** (Flutter):

```bash
cd mobile
flutter pub get
flutter run -d chrome                                          # uses the online server
flutter run -d chrome --dart-define-from-file=env/local-chrome.json   # uses your local server
```

**Tests:**

```bash
cd backend && pytest -q
cd mobile && flutter analyze && flutter test
```

Every push runs both test suites, and every change under `mobile/` builds a new APK and publishes it as a release.

## Guides

- [Beginner guide, step by step (Bengali)](docs/bn-guide.md)
- [Deploy to Render + Neon (Bengali)](docs/deploy-render-neon-bn.md)
- [Set up Groq for fast AI (Bengali)](docs/groq-bn.md)
- [Free Gemini key (Bengali)](docs/free-ai-gemini-bn.md)
- [Single-owner mode (Bengali)](docs/owner-mode-bn.md)

## Privacy

- Secrets live only in the server environment, never in the code.
- Your financial data stays in your own database.
- The AI cannot change anything on its own: every new entry waits for you to tap **Save**.

---

<p align="center">Made by <a href="https://github.com/majednaeem"><b>Naeem</b></a></p>
