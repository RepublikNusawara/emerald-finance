import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/profile/data/profile_controller.dart';
import '../services/supabase_service.dart';
import 'session_prefs.dart';
import '../i18n/locale_controller.dart';

/// Holds the current auth session and drives router redirects.
class AuthController extends ChangeNotifier {
  AuthController._();

  static final AuthController instance = AuthController._();

  StreamSubscription<AuthState>? _sub;
  Session? _session;
  bool _passwordRecovery = false;
  bool _manualSignOut = false;
  String? _notice;

  bool get isConfigured => SupabaseService.isReady;
  bool get isSignedIn => _session != null;
  bool get inPasswordRecovery => _passwordRecovery;
  User? get user => _session?.user;

  /// Auth provider of the current user: 'email', 'google', 'apple'…
  String get provider =>
      (user?.appMetadata['provider'] as String?) ?? 'email';

  Future<void> init() async {
    if (!SupabaseService.isReady) return;
    final auth = SupabaseService.require.auth;
    _session = auth.currentSession;

    // "Remember me" off → do not restore the previous session on launch.
    if (_session != null && !SessionPrefs.rememberSession) {
      _manualSignOut = true;
      await auth.signOut(scope: SignOutScope.local);
      _session = null;
    }

    _sub = auth.onAuthStateChange.listen(_onAuthState, onError: _onAuthError);
    if (_session != null) unawaited(ProfileController.instance.load());
  }

  void _onAuthState(AuthState state) {
    final wasSignedIn = _session != null;
    switch (state.event) {
      case AuthChangeEvent.initialSession:
      case AuthChangeEvent.signedIn:
        _session = state.session;
        if (_session != null) {
          unawaited(ProfileController.instance.load());
        }
      case AuthChangeEvent.tokenRefreshed:
      case AuthChangeEvent.userUpdated:
      case AuthChangeEvent.mfaChallengeVerified:
        _session = state.session ?? _session;
      case AuthChangeEvent.passwordRecovery:
        _session = state.session;
        _passwordRecovery = true;
      case AuthChangeEvent.signedOut:
        if (wasSignedIn && !_manualSignOut) {
          _notice = currentStrings.errSessionExpired;
        }
        _manualSignOut = false;
        _passwordRecovery = false;
        _session = null;
        ProfileController.instance.clear();
      default:
        _session = state.session ?? _session;
    }
    notifyListeners();
  }

  /// Refresh failures (revoked / expired refresh token) end the session.
  Future<void> _onAuthError(Object error) async {
    if (error is AuthException && _session != null) {
      _notice = currentStrings.errSessionExpired;
      _manualSignOut = true;
      _session = null;
      ProfileController.instance.clear();
      notifyListeners();
      try {
        await SupabaseService.require.auth
            .signOut(scope: SignOutScope.local);
      } catch (_) {/* already signed out */}
    }
  }

  void markManualSignOut() => _manualSignOut = true;

  void endPasswordRecovery() {
    _passwordRecovery = false;
    notifyListeners();
  }

  /// One-time message for the login screen (e.g. session expired).
  String? takeNotice() {
    final n = _notice;
    _notice = null;
    return n;
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
