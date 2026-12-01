import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';

/// Single entry point to Supabase. Auth & data access arrive in Stage 02+.
abstract final class SupabaseService {
  static bool _initialized = false;

  static bool get isReady => _initialized;

  static SupabaseClient? get client =>
      _initialized ? Supabase.instance.client : null;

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
    );
    _initialized = true;
  }
}
