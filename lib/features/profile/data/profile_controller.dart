import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../../core/auth/auth_errors.dart';
import '../../../core/theme/theme_controller.dart';
import 'profile.dart';
import 'profile_repository.dart';
import '../../../core/i18n/locale_controller.dart';

/// Signed-in user's profile, shared by every screen.
class ProfileController extends ChangeNotifier {
  ProfileController._();

  static final ProfileController instance = ProfileController._();

  Profile? _profile;
  bool _loading = false;
  String? _error;

  Profile? get profile => _profile;
  bool get isLoading => _loading;
  String? get error => _error;

  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _set(await ProfileRepository.fetch());
      ThemeController.instance
          .setMode(ThemeController.parse(_profile!.themeMode));
      LocaleController.instance.setLanguage(_profile!.language);
    } catch (e) {
      _error = AuthErrors.message(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Saves [changes]; throws a friendly message string on failure.
  Future<void> save(Map<String, dynamic> changes) async {
    try {
      _set(await ProfileRepository.update(changes));
      if (changes.containsKey('language')) {
        LocaleController.instance.setLanguage(_profile!.language);
      }
      notifyListeners();
    } catch (e) {
      throw AuthErrors.message(e);
    }
  }

  Future<void> uploadAvatar(Uint8List bytes, String extension) async {
    try {
      _set(await ProfileRepository.uploadAvatar(bytes, extension: extension));
      notifyListeners();
    } catch (e) {
      throw AuthErrors.message(e);
    }
  }

  /// Optimistic toggle of one notification preference.
  Future<void> setNotificationPref(String key, bool value) async {
    final current = _profile;
    if (current == null) return;
    final prefs = Map<String, bool>.from(current.notificationPrefs)
      ..[key] = value;
    _set(current.copyWith(notificationPrefs: prefs));
    notifyListeners();
    try {
      await save({'notification_prefs': prefs});
    } catch (e) {
      _set(current);
      notifyListeners();
      rethrow;
    }
  }

  void _set(Profile p) => _profile = p;

  void clear() {
    _profile = null;
    _error = null;
    _loading = false;
    notifyListeners();
  }
}
