# Clicksone Mobile App

Clicksone is a shared Flutter Android/iOS client with a local FastAPI backend. The repository keeps the two applications separate so each can be run and tested independently.

## Local layout

- `frontend/` — Flutter project (`lib/app`, `lib/core`, `lib/features`, `lib/shared`, `test`)
- `backend/` — FastAPI, SQLAlchemy, Alembic, SQLite development database, and tests

## Backend on Windows

PowerShell commands from the repository root:

```powershell
py -3.14 -m venv backend\.venv
backend\.venv\Scripts\python.exe -m pip install -r backend\requirements.txt
Copy-Item backend\.env.example backend\.env
Push-Location backend
.\.venv\Scripts\python.exe -m alembic upgrade head
.\.venv\Scripts\python.exe -m app.seed
Pop-Location
```

Start FastAPI in a separate window:

```powershell
Push-Location backend
.\.venv\Scripts\python.exe -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
Pop-Location
```

The health check is `http://127.0.0.1:8000/health`. The local seed account is `demo@clicksone.dev` with password `Clicksone!123`. The second seeded user is used by membership-isolation tests. Database URL, JWT secret, token lifetimes, CORS, environment, and secrets are configured in `backend/.env`; SQLite is the default and PostgreSQL can be selected with a SQLAlchemy URL.

Run backend tests:

```powershell
backend\.venv\Scripts\python.exe -m pytest -q
```

Password reset requests intentionally have a local development mail transport. In development, inspect the one-time token with:

```powershell
Invoke-RestMethod 'http://127.0.0.1:8000/api/v1/auth/dev/latest-reset-token?email=demo@clicksone.dev'
```

Live email delivery is not configured yet. Google and Apple sign-in, public signup, Settings, Home, and Services retain their documented pending/placeholder status.

## Flutter on Windows and Android

```powershell
Push-Location frontend
flutter pub get
flutter analyze
flutter test
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000
Pop-Location
```

The Android emulator reaches the host API through `10.0.2.2`. For a Windows desktop run, use `--dart-define=API_BASE_URL=http://127.0.0.1:8000`. The app stores the access token with `flutter_secure_storage`; Launch and Sign In remain shared Dart screens, and MainShell is opened only after a successful API login.

## Flutter on iOS

On macOS with Xcode and an iOS simulator/device available:

```bash
cd frontend
flutter pub get
flutter run -d ios --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

For a physical iOS device, use an HTTPS API URL reachable from the device and configure signing in `frontend/ios/Runner.xcworkspace`. The same `frontend/lib` code is shared; only native signing and platform permissions belong in `frontend/ios`.

## API scope

- `GET /health` and `GET /api/v1/health`
- `POST /api/v1/auth/login`
- `POST /api/v1/auth/password-reset/request`
- `POST /api/v1/auth/password-reset/confirm`
- `GET /api/v1/profile/me`
- `GET /api/v1/messages/conversations?search=...`
- `GET /api/v1/messages/conversations/{id}`
- `POST /api/v1/messages/conversations/{id}/messages`

Private profile and message routes require a bearer access token and enforce conversation membership. Messages are stored in SQLite locally and survive API/app restarts.
