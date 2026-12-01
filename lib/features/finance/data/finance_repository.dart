import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/auth_errors.dart';
import '../../../core/services/supabase_service.dart';
import 'models.dart';

/// All finance reads/writes. RLS + DB triggers guarantee ownership,
/// currency consistency and transfer rules; this layer just maps data.
abstract final class FinanceRepository {
  static SupabaseClient get _db => SupabaseService.require;

  static String _d(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw AuthErrors.message(e);
    }
  }

  static const _txnSelect = '*, '
      'category:categories(id, user_id, kind, slug, name, icon, color_slot), '
      'account:accounts!transactions_account_id_fkey(id, name, currency), '
      'to_account:accounts!transactions_transfer_account_id_fkey(id, name, currency)';

  // ---------------------------------------------------------------- Accounts
  static Future<List<Account>> accounts() => _guard(() async {
        final rows = await _db.from('accounts').select().order('created_at');
        final balances = await _db
            .from('account_balances')
            .select('account_id, balance');
        final map = {
          for (final b in balances)
            b['account_id'] as String: (b['balance'] as num).toDouble(),
        };
        return [
          for (final r in rows)
            Account.fromJson(r, balance: map[r['id'] as String]),
        ];
      });

  static Future<void> saveAccount({
    String? id,
    required String name,
    required AccountType type,
    required String currency,
    required double openingBalance,
  }) =>
      _guard(() async {
        final data = {
          'name': name.trim(),
          'type': type.db,
          'currency': currency,
          'opening_balance': openingBalance,
        };
        if (id == null) {
          await _db.from('accounts').insert(data);
        } else {
          await _db.from('accounts').update(data).eq('id', id);
        }
      });

  static Future<void> deleteAccount(String id) =>
      _guard(() => _db.from('accounts').delete().eq('id', id));

  // ---------------------------------------------------------------- Categories
  static Future<List<TxnCategory>> categories() => _guard(() async {
        final rows = await _db
            .from('categories')
            .select()
            .order('sort_order')
            .order('name');
        return [for (final r in rows) TxnCategory.fromJson(r)];
      });

  // ---------------------------------------------------------------- Transactions
  static Future<List<Txn>> transactions({
    int limit = 50,
    int offset = 0,
    TxnType? type,
    String? search,
  }) =>
      _guard(() async {
        var q = _db.from('transactions').select(_txnSelect).isFilter('group_id', null);
        if (type != null) q = q.eq('type', type.name);
        final term = search?.trim() ?? '';
        if (term.isNotEmpty) {
          final safe = term.replaceAll(RegExp(r'[%_,()]'), ' ');
          q = q.ilike('description', '%$safe%');
        }
        final rows = await q
            .order('occurred_on', ascending: false)
            .order('created_at', ascending: false)
            .range(offset, offset + limit - 1);
        return [for (final r in rows) Txn.fromJson(r)];
      });

  static Future<void> saveTransaction({
    String? id,
    required TxnType type,
    required String accountId,
    required double amount,
    required DateTime date,
    String? categoryId,
    String? description,
    String? toAccountId,
    double? transferAmount,
  }) =>
      _guard(() async {
        final note = description?.trim();
        final data = <String, dynamic>{
          'type': type.name,
          'account_id': accountId,
          'amount': amount,
          'occurred_on': _d(date),
          'category_id': type == TxnType.transfer ? null : categoryId,
          'description': (note == null || note.isEmpty) ? null : note,
          'transfer_account_id': type == TxnType.transfer ? toAccountId : null,
          'transfer_amount': type == TxnType.transfer
              ? (transferAmount ?? amount)
              : null,
        };
        if (id == null) {
          await _db.from('transactions').insert(data);
        } else {
          await _db.from('transactions').update(data).eq('id', id);
        }
      });

  static Future<void> deleteTransaction(String id) =>
      _guard(() => _db.from('transactions').delete().eq('id', id));

  // ---------------------------------------------------------------- Dashboard
  static Future<DashboardData> dashboard({
    required String currency,
    required DateTime from,
    required DateTime to,
  }) =>
      _guard(() async {
        final res = await _db.rpc('dashboard', params: {
          'p_currency': currency,
          'p_from': _d(from),
          'p_to': _d(to),
        });
        return DashboardData.fromJson(Map<String, dynamic>.from(res as Map));
      });
}
