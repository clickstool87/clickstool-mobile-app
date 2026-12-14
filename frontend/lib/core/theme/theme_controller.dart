import 'package:flutter/material.dart';

/// Where the chosen mode is saved between app launches.
///
/// The default [MemoryThemeModeStorage] forgets it on restart. To remember
/// it, add `shared_preferences` (or save it in Firebase with the user's
/// profile) and implement these two methods; nothing else changes.
abstract interface class ThemeModeStorage {
  Future<ThemeMode?> read();
  Future<void> write(ThemeMode mode);
}

class MemoryThemeModeStorage implements ThemeModeStorage {
  ThemeMode? _mode;

  @override
  Future<ThemeMode?> read() async => _mode;

  @override
  Future<void> write(ThemeMode mode) async => _mode = mode;
}

/// Holds the user's choice: follow the phone (system), light or dark.
///
/// Create one for the whole app and give it to [ThemeScope]. Screens then
/// call `ThemeScope.of(context).toggle(context)` or `setMode(...)`.
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController({
    ThemeMode initialMode = ThemeMode.system,
    ThemeModeStorage? storage,
  }) : _storage = storage ?? MemoryThemeModeStorage(),
       super(initialMode);

  final ThemeModeStorage _storage;

  ThemeMode get mode => value;

  /// Loads the saved mode, if any. Call once before `runApp`.
  Future<void> load() async {
    final saved = await _storage.read();
    if (saved != null) value = saved;
  }

  Future<void> setMode(ThemeMode mode) async {
    if (mode == value) return;
    value = mode;
    await _storage.write(mode);
  }

  /// Whether the app is showing dark colours right now; with
  /// [ThemeMode.system] this follows the phone's setting.
  bool isDark(BuildContext context) => switch (value) {
    ThemeMode.dark => true,
    ThemeMode.light => false,
    ThemeMode.system =>
      MediaQuery.platformBrightnessOf(context) == Brightness.dark,
  };

  /// Switches between light and dark (leaving "system" if it was on).
  Future<void> toggle(BuildContext context) =>
      setMode(isDark(context) ? ThemeMode.light : ThemeMode.dark);
}
