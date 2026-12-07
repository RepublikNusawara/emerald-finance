import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/auth_controller.dart';

/// Optional app PIN (4–6 digits), stored per user on this device only
/// (salted SHA-256; the PIN itself is never saved). When on, the app is
/// locked when it opens and when it comes back after more than a minute.
class AppLock extends ChangeNotifier with WidgetsBindingObserver {
  AppLock._();

  static final AppLock instance = AppLock._();

  static const minLength = 4;
  static const maxLength = 6;
  static const relockAfter = Duration(minutes: 1);
  static const maxAttempts = 5;

  SharedPreferences? _prefs;
  String? _uid;
  bool _locked = false;
  DateTime? _leftAt;
  int _failed = 0;

  bool get locked => _locked && _uid != null && enabled;
  int get failedAttempts => _failed;

  String get _hashKey => 'app_pin_hash_$_uid';
  String get _saltKey => 'app_pin_salt_$_uid';
  String get _lenKey => 'app_pin_len_$_uid';
  String get _bioKey => 'app_biometric_$_uid';

  bool get enabled => _uid != null && (_prefs?.getString(_hashKey) != null);

  /// Number of digits of the saved PIN (to submit as soon as it is typed).
  int get pinLength => _prefs?.getInt(_lenKey) ?? maxLength;

  /// Biometric unlock (Face ID / fingerprint) chosen by the user. Only
  /// meaningful when a PIN is set — the PIN is always the fallback.
  bool get biometricEnabled => enabled && (_prefs?.getBool(_bioKey) ?? false);

  Future<void> setBiometric(bool on) async {
    if (_uid == null) return;
    await _prefs?.setBool(_bioKey, on);
    notifyListeners();
  }

  /// Unlock after a successful biometric match (no PIN typed).
  void unlockWithBiometric() {
    _failed = 0;
    _locked = false;
    notifyListeners();
  }

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _uid = AuthController.instance.user?.id;
    // A restored session opens locked; a fresh sign-in does not.
    _locked = enabled;
    AuthController.instance.addListener(_onAuth);
    WidgetsBinding.instance.addObserver(this);
  }

  void _onAuth() {
    final uid = AuthController.instance.user?.id;
    if (uid == _uid) return;
    _uid = uid;
    _locked = false;
    _failed = 0;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _leftAt ??= DateTime.now();
      case AppLifecycleState.resumed:
        final left = _leftAt;
        _leftAt = null;
        if (left != null && enabled && DateTime.now().difference(left) > relockAfter) {
          _locked = true;
          notifyListeners();
        }
      default:
        break;
    }
  }

  static String _hash(String salt, String pin) {
    List<int> h = utf8.encode('$salt:$pin');
    for (var i = 0; i < 2000; i++) {
      h = sha256.convert(h).bytes;
    }
    return base64Encode(h);
  }

  static bool validFormat(String pin) =>
      pin.length >= minLength && pin.length <= maxLength && RegExp(r'^\d+$').hasMatch(pin);

  Future<void> setPin(String pin) async {
    if (_uid == null || !validFormat(pin)) return;
    final r = math.Random.secure();
    final salt = base64Encode(List<int>.generate(16, (_) => r.nextInt(256)));
    await _prefs?.setString(_saltKey, salt);
    await _prefs?.setString(_hashKey, _hash(salt, pin));
    await _prefs?.setInt(_lenKey, pin.length);
    _locked = false;
    notifyListeners();
  }

  bool check(String pin) {
    final salt = _prefs?.getString(_saltKey);
    final hash = _prefs?.getString(_hashKey);
    if (salt == null || hash == null) return false;
    return _hash(salt, pin) == hash;
  }

  /// Unlocks when [pin] is right. Returns false (and counts) when wrong.
  bool unlock(String pin) {
    if (check(pin)) {
      _failed = 0;
      _locked = false;
      notifyListeners();
      return true;
    }
    _failed++;
    notifyListeners();
    return false;
  }

  Future<void> disable() async {
    await _prefs?.remove(_hashKey);
    await _prefs?.remove(_saltKey);
    await _prefs?.remove(_lenKey);
    await _prefs?.remove(_bioKey);
    _locked = false;
    _failed = 0;
    notifyListeners();
  }
}
