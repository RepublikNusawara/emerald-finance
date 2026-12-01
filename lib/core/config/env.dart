import 'package:flutter/foundation.dart';

/// Compile-time environment values.
///
/// Pass them with --dart-define (never commit secret keys):
///   flutter run --dart-define-from-file=env.json
abstract final class Env {
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get hasSupabase =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Deep link used by email links & OAuth on Android/iOS.
  /// Must be listed in Supabase → Auth → URL Configuration → Redirect URLs.
  static const String mobileRedirect = 'emeraldfinance://login-callback';

  /// Where Supabase should send the user back after email links / OAuth.
  static String get authRedirectUrl {
    if (!kIsWeb) return mobileRedirect;
    final base = Uri.base;
    return '${base.origin}${base.path}';
  }
}
