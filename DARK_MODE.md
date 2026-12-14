# Dark mode

Everything is in `frontend/lib/core/theme/`. Import it all with:

```dart
import 'package:clicksone_app/core/theme/dark_mode.dart';
```

| File | What it does |
|---|---|
| `app_colors.dart` | Light and dark colours (`AppColors.light`, `AppColors.dark`) and `context.colors` |
| `app_themes.dart` | `AppThemes.light` / `AppThemes.dark` ThemeData for `MaterialApp` |
| `theme_controller.dart` | Holds the choice: System, Light or Dark (`toggle`, `setMode`) |
| `theme_scope.dart` | `ThemeScope.of(context)` to reach the controller; `ThemedApp` wrapper |
| `dark_mode_toggle.dart` | Ready widgets: `DarkModeSwitch`, `DarkModeTile`, `ThemeModePicker` |

Icons for every screen are in `frontend/lib/core/icons/app_icons.dart` (Material
Symbols Rounded only, no emojis).

## Connecting it (3 steps, after Zubaria's code is merged)

### 1. Wrap the app (`frontend/lib/app/clicksone_app.dart`)

```dart
final themeController = ThemeController(); // starts on "System"

class ClicksoneApp extends StatelessWidget {
  const ClicksoneApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ThemedApp(
      controller: themeController,
      builder: (theme, darkTheme, mode) => MaterialApp(
        title: 'Clicksone',
        debugShowCheckedModeBanner: false,
        theme: theme,         // was ClicksoneTheme.light
        darkTheme: darkTheme,
        themeMode: mode,
        home: const LaunchScreen(),
        // keep the existing routes
      ),
    );
  }
}
```

### 2. Replace fixed colours in the screens

| Before | After |
|---|---|
| `Colors.white` (cards, sheets) | `context.colors.surface` |
| `Color(0xFFF8F7FC)` (page) | `context.colors.background` |
| `ClicksoneColors.text` | `context.colors.text` |
| `ClicksoneColors.mutedText` | `context.colors.mutedText` |
| `ClicksoneColors.purple` | `context.colors.primary` |
| `ClicksoneColors.purpleSoft` | `context.colors.primarySoft` |
| `ClicksoneColors.border` | `context.colors.border` |
| `ClicksoneColors.background` (dark headers) | `context.colors.header` |

`context.colors` is not `const`, so remove `const` from the widgets that use
it. The dark headers and the Services carousel stay dark in both modes.

For the status bar on light pages use `context.colors.statusBar`, e.g.
`AnnotatedRegion(value: context.colors.statusBar, child: ...)`.

### 3. Add the switch to Settings or Profile

```dart
const DarkModeTile()      // row with moon icon + switch
const ThemeModePicker()   // System / Light / Dark
```

Or from any button: `ThemeScope.of(context).toggle(context);`

## Remembering the choice

Right now the choice is forgotten when the app restarts. To keep it, add
`shared_preferences` and implement `ThemeModeStorage` (two methods), then:

```dart
final themeController = ThemeController(storage: PrefsThemeModeStorage());
await themeController.load(); // in main(), before runApp
```

It can also be saved to Firebase with the user's profile on Friday.

## Already using it

- Service details screen, package cards and tag chips (Services part).
- Screens that are not converted yet still work: `context.colors` falls back
  to the light colours.

## Status (14 Dec, after merging Zubaria's backend branch)

All three steps are done for her current screens:

- `frontend/lib/app/clicksone_app.dart` is wrapped in `ThemedApp` (`appThemeController`).
- Sign In, Forgot Password, Messages, Conversation, Profile, the nav bar, the
  text fields and the pending tabs use `context.colors`. Launch and the
  purple headers stay as designed in both modes.
- Profile's Settings gear opens a sheet with `DarkModeTile`.
- `test/dark_mode_test.dart` checks the switch turns her screens dark.

Not done yet: the choice resets when the app restarts (see "Remembering the
choice" above).
