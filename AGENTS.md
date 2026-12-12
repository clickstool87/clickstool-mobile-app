# Clicksone Mobile App

## Project structure

- `lib/app/`: app shell, theme, navigation, and pending tab placeholders
- `lib/features/auth/screens/`: Launch, Sign In, and Forgot Password screens
- `lib/features/messages/`: Messages Inbox and conversation data
- `lib/features/profile/`: Profile and active-service data
- `lib/shared/widgets/`: reusable branding, buttons, inputs, and bottom navigation
- `test/`: Flutter widget tests

## Development notes

- This is one Flutter project shared by Android and iOS. Keep platform-specific setup in the generated `android/` and `ios/` folders only when needed, and keep product UI and behavior in shared Dart code.
- Use the supplied Figma screens as the visual reference for spacing, colors, typography, gradients, and responsive behavior.
- Backend-dependent actions should remain visibly pending until the integration milestone.

## Verification

Run from the repository root:

```text
flutter pub get
dart format lib test
flutter analyze
flutter test
```

Device verification is performed separately on an Android emulator and an iOS simulator/device.
