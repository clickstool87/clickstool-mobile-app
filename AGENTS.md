# Clicksone repository instructions

## Structure

- `frontend/`: shared Flutter application for Android and iOS.
  - `frontend/lib/app/`: startup, routes, theme, session gate, and shared shell.
  - `frontend/lib/core/`: API configuration and secure session storage.
  - `frontend/lib/features/`: auth, messages, and profile models, repositories, and screens.
  - `frontend/lib/shared/widgets/`: reusable branding, fields, buttons, and bottom navigation.
  - `frontend/test/`: Flutter widget tests.
  - `frontend/assets/apex/apex_home.html`: Apex's island, version 2 (one generated file; do not edit it, its source is in Umar's ClicksOne_Apex_Home_v2 package).
  - `frontend/lib/home/`: version 2 `ApexScene` (loads the island with `loadFlutterAsset`, works offline) and `ClicksOneLoading`; `home_screen.dart` there is the package's sample and is not used.
  - `frontend/lib/features/home/services/assistant_service.dart`: offline specialist matching interface.
- `backend/`: local FastAPI service.
  - `backend/app/main.py`: FastAPI entry point.
  - `backend/app/api/`: versioned auth, profile, and messages routes.
  - `backend/app/models/`, `schemas/`, and `services/`: persistence, API contracts, and business helpers.
  - `backend/alembic/`: database migration configuration and revisions.
  - `backend/tests/`: API and security tests.

## Shared development rules

Flutter code is shared by Android and iOS. Keep platform-specific setup in `frontend/android/` or `frontend/ios/`; keep screens and behavior in shared Dart. Use the supplied Figma references for layout, gradients, typography, and responsive behavior. Demo data must be labeled; authenticated production routes must use the API.

Do not commit `backend/.env`, local SQLite databases, virtual environments, Flutter build output, or secrets. Copy `backend/.env.example` to `backend/.env` for local overrides. Release API configuration must use HTTPS. Android emulator API access uses `http://10.0.2.2:8000`; Windows uses `http://127.0.0.1:8000`.

The Apex offline demo is run with `--dart-define=CLICKSONE_OFFLINE=true`; it opens the shared Home shell without authentication. The raw `frontend/handover/` folder is ignored and must not be committed.

## Windows verification commands

From the repository root:

```powershell
py -3.14 -m venv backend\.venv
backend\.venv\Scripts\python.exe -m pip install -r backend\requirements.txt
Copy-Item backend\.env.example backend\.env
Push-Location backend
.\.venv\Scripts\python.exe -m alembic upgrade head
.\.venv\Scripts\python.exe -m app.seed
Pop-Location

Push-Location frontend
flutter pub get
flutter analyze
flutter test
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000
Pop-Location
```

Start the API in a separate PowerShell window:

```powershell
Push-Location backend
.\.venv\Scripts\python.exe -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
Pop-Location
```

The seeded local account is `demo@clicksone.dev` / `Clicksone!123`. Use `backend\.venv\Scripts\python.exe -m pytest -q` for backend tests. A development reset request writes a local token to `mail_outbox`; query it with `/api/v1/auth/dev/latest-reset-token?email=demo@clicksone.dev`.
