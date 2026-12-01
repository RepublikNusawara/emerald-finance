import 'package:shared_preferences/shared_preferences.dart';

/// Device-local preferences that must survive restarts.
abstract final class SessionPrefs {
  static const _rememberKey = 'remember_session';
  static const _themeKey = 'theme_mode';
  static const _languageKey = 'language';

  static SharedPreferences? _prefs;

  static Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  static bool get rememberSession => _prefs?.getBool(_rememberKey) ?? true;

  static Future<void> setRememberSession(bool value) async =>
      _prefs?.setBool(_rememberKey, value);

  static String? get themeMode => _prefs?.getString(_themeKey);

  static Future<void> setThemeMode(String value) async =>
      _prefs?.setString(_themeKey, value);

  static String? get language => _prefs?.getString(_languageKey);

  static Future<void> setLanguage(String value) async =>
      _prefs?.setString(_languageKey, value);
}
