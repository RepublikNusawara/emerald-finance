import 'dart:async';

import 'package:flutter/foundation.dart';

import '../auth/auth_controller.dart';
import 'supabase_service.dart';

/// Sends uncaught errors to `public.client_errors` (insert-only, rate-limited
/// server-side). Never throws, never blocks the UI, skips duplicates and
/// stays quiet when signed out or offline.
abstract final class ErrorReporter {
  static const version = '1.0.0';
  static const _maxPerSession = 20;
  static final _seen = <String>{};
  static String? route;

  static void install() {
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      previous?.call(details);
      report(details.exception, details.stack);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      report(error, stack);
      return false; // let the framework log it as usual
    };
  }

  static void report(Object error, StackTrace? stack) {
    if (kDebugMode || !SupabaseService.isReady) return;
    if (!AuthController.instance.isSignedIn) return;
    final message = _clip(error.toString(), 2000);
    if (_seen.length >= _maxPerSession || !_seen.add(message)) return;
    unawaited(() async {
      try {
        await SupabaseService.require.from('client_errors').insert({
          'message': message,
          'stack': stack == null ? null : _clip(stack.toString(), 8000),
          'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
          'app_version': version,
          if (route != null) 'route': _clip(route!, 200),
        });
      } catch (_) {/* offline or blocked — ignore */}
    }());
  }

  static String _clip(String s, int n) => s.length <= n ? s : s.substring(0, n);
}
