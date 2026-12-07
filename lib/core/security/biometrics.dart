import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

/// Thin wrapper over device biometrics (Face ID / Touch ID / fingerprint).
/// Not supported on web — every call there resolves to "unavailable".
abstract final class Biometrics {
  static final LocalAuthentication _auth = LocalAuthentication();

  /// True when the device has biometrics enrolled and usable.
  static Future<bool> available() async {
    if (kIsWeb) return false;
    try {
      if (!await _auth.isDeviceSupported()) return false;
      if (!await _auth.canCheckBiometrics) return false;
      final types = await _auth.getAvailableBiometrics();
      return types.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Prompts the OS biometric sheet. Returns true only on a successful match.
  /// Any cancel, lockout or error returns false (caller falls back to PIN).
  static Future<bool> authenticate(String reason) async {
    if (kIsWeb) return false;
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}
