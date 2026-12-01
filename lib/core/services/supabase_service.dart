import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../i18n/locale_controller.dart';

/// Single entry point to Supabase.
abstract final class SupabaseService {
  static bool _initialized = false;

  static bool get isReady => _initialized;

  static SupabaseClient? get client =>
      _initialized ? Supabase.instance.client : null;

  /// Use only after checking [isReady].
  static SupabaseClient get require {
    final c = client;
    if (c == null) {
      throw StateError(currentStrings.errNoBackend);
    }
    return c;
  }

  static Future<void> initialize() async {
    if (!Env.hasSupabase) {
      debugPrint(
        '[Supabase] SUPABASE_URL / SUPABASE_ANON_KEY not provided. '
        'Running UI-only mode.',
      );
      return;
    }
    await Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        autoRefreshToken: true,
      ),
    );
    _initialized = true;
  }
}
