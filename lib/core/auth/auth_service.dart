import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/finance/data/finance_repository.dart';
import '../../features/profile/data/profile_repository.dart';
import '../config/env.dart';
import '../services/supabase_service.dart';
import 'auth_controller.dart';
import 'auth_errors.dart';
import 'session_prefs.dart';
import '../i18n/locale_controller.dart';

/// Thin, testable wrapper over Supabase Auth.
/// Every method throws a user-friendly String on failure.
abstract final class AuthService {
  static GoTrueClient get _auth => SupabaseService.require.auth;

  static Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw AuthErrors.message(e);
    }
  }

  /// Returns true when the user must confirm their email first.
  static Future<bool> signUp({
    required String fullName,
    required String email,
    required String password,
    required String country,
    required String currency,
  }) {
    return _guard(() async {
      final res = await _auth.signUp(
        email: email.trim(),
        password: password,
        emailRedirectTo: Env.authRedirectUrl,
        data: {
          'full_name': fullName.trim(),
          'country': country,
          'currency': currency,
          'language': LocaleController.instance.value,
        },
      );
      // Supabase hides "already registered" behind an empty identity list.
      final identities = res.user?.identities;
      if (res.user != null && identities != null && identities.isEmpty) {
        throw AuthException(
          currentStrings.errUserExists,
          code: 'user_already_exists',
        );
      }
      await SessionPrefs.setRememberSession(true);
      return res.session == null;
    });
  }

  static Future<void> signIn({
    required String email,
    required String password,
    required bool remember,
  }) {
    return _guard(() async {
      await SessionPrefs.setRememberSession(remember);
      await _auth.signInWithPassword(email: email.trim(), password: password);
    });
  }

  static Future<void> signInWithProvider(
    OAuthProvider provider, {
    required bool remember,
  }) {
    return _guard(() async {
      await SessionPrefs.setRememberSession(remember);
      await _auth.signInWithOAuth(provider, redirectTo: Env.authRedirectUrl);
    });
  }

  static Future<void> sendPasswordReset(String email) => _guard(
        () => _auth.resetPasswordForEmail(
          email.trim(),
          redirectTo: Env.authRedirectUrl,
        ),
      );

  static Future<void> resendConfirmation(String email) => _guard(
        () => _auth.resend(
          type: OtpType.signup,
          email: email.trim(),
          emailRedirectTo: Env.authRedirectUrl,
        ),
      );

  /// Re-checks the current password before allowing a change.
  static Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return _guard(() async {
      final email = _auth.currentUser?.email;
      if (email == null) throw StateError(currentStrings.errNotSignedIn);
      try {
        await _auth.signInWithPassword(
          email: email,
          password: currentPassword,
        );
      } on AuthException {
        throw StateError(currentStrings.errWrongCurrentPassword);
      }
      await _auth.updateUser(UserAttributes(password: newPassword));
    });
  }

  /// Used after a password-recovery link.
  static Future<void> setNewPassword(String newPassword) => _guard(
        () => _auth.updateUser(UserAttributes(password: newPassword)),
      );

  static Future<void> signOut() => _guard(() async {
        AuthController.instance.markManualSignOut();
        await _auth.signOut();
      });

  /// Checks open group balances first (nothing is removed if blocked), then
  /// removes the user's avatar and private attachments, then the auth user.
  /// Shared group history stays so other members' balances never change.
  static Future<void> deleteAccount() => _guard(() async {
        final db = SupabaseService.require;
        final blockers = await db.rpc('account_deletion_blockers');
        if (blockers is List && blockers.isNotEmpty) {
          throw PostgrestException(
              message: 'Settle your group balances before deleting your account');
        }
        try {
          await ProfileRepository.removeAvatarFiles();
        } catch (_) {/* no files — continue */}
        try {
          await FinanceRepository.removeAllMyAttachments();
        } catch (_) {/* no files — continue */}
        await db.rpc('delete_own_account');
        AuthController.instance.markManualSignOut();
        await _auth.signOut(scope: SignOutScope.local);
      });

  /// Which external providers are enabled in Supabase (google, apple…).
  static Future<Set<String>> enabledProviders() async {
    if (!SupabaseService.isReady) return {};
    try {
      final res = await http.get(
        Uri.parse('${Env.supabaseUrl}/auth/v1/settings'),
        headers: {'apikey': Env.supabaseAnonKey},
      );
      if (res.statusCode != 200) return {};
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final external = (body['external'] as Map?) ?? {};
      return {
        for (final e in external.entries)
          if (e.value == true) '${e.key}',
      };
    } catch (_) {
      return {};
    }
  }
}
