import 'package:shared_preferences/shared_preferences.dart';

/// Device-local preferences that must survive restarts.
abstract final class SessionPrefs {
  static const _rememberKey = 'remember_session';
  static const _themeKey = 'theme_mode';
  static const _languageKey = 'language';
  static const _pendingInviteKey = 'pending_group_invite';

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

  /// Group invite token opened while signed out; resumed after sign-in.
  static String? get pendingInvite => _prefs?.getString(_pendingInviteKey);

  static Future<void> setPendingInvite(String? token) async => token == null
      ? _prefs?.remove(_pendingInviteKey)
      : _prefs?.setString(_pendingInviteKey, token);
}
