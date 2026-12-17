# ClicksOne Apex offline Android demo

This branch contains the local Apex Home handover. The ZIP handover is kept in
`frontend/handover/` for review and is ignored; the app bundle uses only the
copied files under `frontend/assets/apex_home/`.

## Debug APK, offline entry, and install

From the repository root in Windows PowerShell:

```powershell
Push-Location frontend
flutter pub get
flutter build apk --debug --dart-define=CLICKSONE_OFFLINE=true
adb install -r build\app\outputs\flutter-apk\app-debug.apk
adb shell am force-stop clicksone.app
adb shell monkey -p clicksone.app 1
Pop-Location
```

The installable debug APK is `frontend/build/app/outputs/flutter-apk/app-debug.apk`.
The offline flag opens Home directly and keeps the connected Firebase/FastAPI
entry available for normal builds without that flag.

## Development run

```powershell
Push-Location frontend
flutter run -d emulator-5554 --dart-define=CLICKSONE_OFFLINE=true
Pop-Location
```

The Apex page is served by the app on loopback only. No backend, AI provider,
or internet connection is required for the Apex scene, schedule, assistant
matching, or four-tab navigation.

## Release signing

Keep the company upload keystore outside the repository. For local builds,
set `storeFile`, `storePassword`, `keyAlias`, and `keyPassword` in the ignored
`frontend/android/key.properties`. An interactive build or CI job can pass
the same values through `CLICKSONE_UPLOAD_STORE_FILE`,
`CLICKSONE_UPLOAD_STORE_PASSWORD`, `CLICKSONE_UPLOAD_KEY_ALIAS`, and
`CLICKSONE_UPLOAD_KEY_PASSWORD` in the build process environment.

From a shell with the signing credentials configured, run:

```powershell
Push-Location frontend
flutter build appbundle --release --dart-define=CLICKSONE_OFFLINE=true
Pop-Location
```

Expected output: `frontend/build/app/outputs/bundle/release/app-release.aab`.
No signed AAB is claimed until the intended Play Console upload key and
application ID are confirmed.

## Release checklist

- `flutter analyze`
- `flutter test`
- `flutter build apk --debug --dart-define=CLICKSONE_OFFLINE=true`
- Fresh install with airplane mode enabled
- Apex scene ready state, retry state, schedule previews at 07:00, 13:00,
  19:00, and 23:00, then return to live activity
- Assistant search, local response, specialist matching, close, and resume
- All 14 specialists, Home/Services/Messages/Profile, Android back, rotation,
  background/resume, Profile About / Credits
- One low-end and one mid-range Android performance run
- Confirm attribution and the application ID before Play distribution
