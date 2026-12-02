import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/services/supabase_service.dart';

/// Bumps [revision] whenever the user's financial data changes — locally or
/// from another device (Supabase Realtime). Screens listen and refetch.
class FinanceEvents extends ChangeNotifier {
  FinanceEvents._() {
    AuthController.instance.addListener(_syncSubscription);
    _syncSubscription();
  }

  static final FinanceEvents instance = FinanceEvents._();

  static const _tables = [
    'transactions',
    'accounts',
    'budgets',
    'debts',
    'debt_payments',
    'recurring_transactions',
  ];

  int _revision = 0;
  int get revision => _revision;

  RealtimeChannel? _channel;
  String? _uid;
  Timer? _debounce;

  /// Call after a local insert/update/delete.
  void changed() {
    _debounce?.cancel();
    _revision++;
    notifyListeners();
  }

  void _remoteChange() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), changed);
  }

  Future<void> _processRecurring() async {
    try {
      await SupabaseService.require.rpc('process_my_recurring');
      changed();
    } catch (_) {/* cron will catch up */}
  }

  void _syncSubscription() {
    if (!SupabaseService.isReady) return;
    final uid = AuthController.instance.user?.id;
    if (uid == _uid) return;
    _uid = uid;
    final client = SupabaseService.require;
    if (_channel != null) {
      client.removeChannel(_channel!);
      _channel = null;
    }
    if (uid == null) {
      changed();
      return;
    }

    var channel = client.channel('finance-$uid');
    for (final table in _tables) {
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'user_id',
          value: uid,
        ),
        callback: (_) => _remoteChange(),
      );
    }
    _channel = channel..subscribe();
    // Catch up on recurring schedules due while the app was closed.
    unawaited(_processRecurring());
    changed();
  }
}
