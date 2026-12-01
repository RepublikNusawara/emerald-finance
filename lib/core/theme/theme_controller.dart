import 'package:flutter/material.dart';

import '../auth/session_prefs.dart';

/// App-wide theme mode, persisted on device (and synced to the profile).
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController._() : super(ThemeMode.system);

  static final ThemeController instance = ThemeController._();

  static ThemeMode parse(String? value) => switch (value) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  static String serialize(ThemeMode mode) => switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      };

  /// Restore the last choice saved on this device.
  void restore() => value = parse(SessionPrefs.themeMode);

  void setMode(ThemeMode mode) {
    value = mode;
    SessionPrefs.setThemeMode(serialize(mode));
  }
}
