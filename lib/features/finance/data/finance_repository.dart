import 'dart:math' as math;
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/auth_errors.dart';
import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/services/supabase_service.dart';
import 'models.dart';

/// All finance reads/writes. RLS + DB triggers guarantee ownership,
/// currency consistency and transfer rules; this layer just maps data.
/// Amounts are sent as exact decimal strings (numeric columns).
abstract final class FinanceRepository {
  static SupabaseClient get _db => SupabaseService.require;

  static const _attachmentsBucket = 'attachments';

  static String _d(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String get _uid {
    final id = _db.auth.currentUser?.id;
    if (id == null) throw StateError(currentStrings.errNotSignedIn);
    return id;
  }

  static Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw AuthErrors.message(e);
    }
  }

  static String? _clean(String? v) {
    final t = v?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  static const _categorySelect =
      'id, user_id, kind, slug, name, icon, color_slot';

  static const _txnSelect = '*, '
      'category:transaction_categories($_categorySelect), '
      'account:accounts!transactions_account_id_fkey(id, name, currency), '
      'to_account:accounts!transactions_transfer_account_id_fkey(id, name, currency)';

  // ---------------------------------------------------------------- Accounts
  static Future<List<Account>> accounts() => _guard(() async {
        final rows = await _db.from('accounts').select().order('created_at');
        final balances = await _db
            .from('account_balances')
            .select('account_id, balance, holdings_value');
        final map = {
          for (final b in balances)
            b['account_id'] as String: (
              (b['balance'] as num).toDouble(),
              ((b['holdings_value'] as num?) ?? 0).toDouble(),
            ),
        };
        return [
          for (final r in rows)
            Account.fromJson(r,
                balance: map[r['id'] as String]?.$1,
                holdingsValue: map[r['id'] as String]?.$2 ?? 0),
        ];
      });

  static Future<void> setAccountArchived(String id, bool archived) => _guard(
      () => _db.from('accounts').update({'is_archived': archived}).eq('id', id));

  /// Creates or updates an account; returns its id.
  static Future<String> saveAccount({
    String? id,
    required String name,
    required AccountType type,
    required String currency,
    required double openingBalance,
    String? exchange,
    bool excludeFromTotals = false,
  }) =>
      _guard(() async {
        final data = {
          'exclude_from_totals': excludeFromTotals,
          'name': name.trim(),
          'type': type.db,
          'currency': currency,
          'exchange': type == AccountType.investment ? exchange : null,
          'opening_balance': Money.toDb(openingBalance, currency),
        };
        if (id == null) {
          final row = await _db.from('accounts').insert(data).select('id').single();
          return row['id'] as String;
        }
        await _db.from('accounts').update(data).eq('id', id);
        return id;
      });

  static Future<void> deleteAccount(String id) =>
      _guard(() => _db.from('accounts').delete().eq('id', id));

  // ---------------------------------------------------------------- Categories
  static Future<List<TxnCategory>> categories() => _guard(() async {
        final rows = await _db
            .from('transaction_categories')
            .select()
            .order('sort_order')
            .order('name');
        return [for (final r in rows) TxnCategory.fromJson(r)];
      });

  // ---------------------------------------------------------------- Transactions
  /// Every personal transaction in one currency and date range (oldest first),
  /// for report exports. Fetched in pages so large ranges are complete.
  static Future<List<Txn>> transactionsForReport({
    required String currency,
    required DateTime from,
    required DateTime to,
    int max = 20000,
  }) =>
      _guard(() async {
        const page = 1000;
        final out = <Txn>[];
        for (var offset = 0; offset < max; offset += page) {
          final rows = await _db
              .from('transactions')
              .select(_txnSelect)
              .isFilter('group_id', null)
              .eq('currency', currency)
              .gte('occurred_on', _d(from))
              .lte('occurred_on', _d(to))
              .order('occurred_on', ascending: true)
              .order('created_at', ascending: true)
              .range(offset, offset + page - 1);
          out.addAll([for (final r in rows) Txn.fromJson(r)]);
          if (rows.length < page) break;
        }
        return out;
      });

  static Future<List<Txn>> transactions({
    TxnQuery query = const TxnQuery(),
    int limit = 50,
    int offset = 0,
  }) =>
      _guard(() async {
        var q = _db
            .from('transactions')
            .select(_txnSelect)
            .isFilter('group_id', null);
        if (query.type != null) q = q.eq('type', query.type!.name);
        if (query.categoryId != null) {
          q = q.eq('category_id', query.categoryId!);
        }
        if (query.accountId != null) {
          q = q.or('account_id.eq.${query.accountId},'
              'transfer_account_id.eq.${query.accountId}');
        }
        if (query.from != null) q = q.gte('occurred_on', _d(query.from!));
        if (query.to != null) q = q.lte('occurred_on', _d(query.to!));
        final term = query.search.trim().toLowerCase();
        if (term.isNotEmpty) {
          final safe = term.replaceAll(RegExp(r'[%_,()*\\]'), ' ');
          q = q.ilike('search_text', '%$safe%');
        }
        final asc = query.oldestFirst;
        final rows = await q
            .order('occurred_on', ascending: asc)
            .order('created_at', ascending: asc)
            .range(offset, offset + limit - 1);
        return [for (final r in rows) Txn.fromJson(r)];
      });

  static Future<Txn> transaction(String id) => _guard(() async {
        final row = await _db
            .from('transactions')
            .select(_txnSelect)
            .eq('id', id)
            .single();
        return Txn.fromJson(row);
      });

  static Future<void> saveTransaction({
    String? id,
    required TxnType type,
    required String accountId,
    required String currency,
    required double amount,
    required DateTime date,
    String? categoryId,
    String? description,
    String? merchant,
    String? notes,
    String? attachmentPath,
    String? toAccountId,
    String? toCurrency,
    double? transferAmount,
    double? exchangeRate,
    String? clientRef,
  }) =>
      _guard(() async {
        final isTransfer = type == TxnType.transfer;
        final data = <String, dynamic>{
          'type': type.name,
          'account_id': accountId,
          'amount': Money.toDb(amount, currency),
          'occurred_on': _d(date),
          'category_id': isTransfer ? null : categoryId,
          'description': _clean(description),
          'merchant': type == TxnType.expense ? _clean(merchant) : null,
          'notes': _clean(notes),
          'attachment_path': attachmentPath,
          'transfer_account_id': isTransfer ? toAccountId : null,
          'transfer_amount': isTransfer
              ? Money.toDb(transferAmount ?? amount, toCurrency ?? currency)
              : null,
          'exchange_rate': isTransfer && exchangeRate != null
              ? exchangeRate.toStringAsFixed(8)
              : null,
        };
        if (id == null) {
          try {
            await _db
                .from('transactions')
                .insert({...data, 'client_ref': clientRef});
          } on PostgrestException catch (e) {
            // Same form submitted twice (double tap / retry): already saved.
            final dup = e.code == '23505' &&
                (e.message.contains('client_ref') ||
                    (e.details?.toString().contains('client_ref') ?? false));
            if (!dup) rethrow;
          }
        } else {
          await _db.from('transactions').update(data).eq('id', id);
        }
      });

  /// A matching transfer saved in the last 10 minutes (possible duplicate).
  static Future<bool> hasRecentTransfer({
    required String fromId,
    required String toId,
    required double amount,
    required String currency,
    required DateTime date,
  }) =>
      _guard(() async {
        final since = DateTime.now()
            .toUtc()
            .subtract(const Duration(minutes: 10))
            .toIso8601String();
        final rows = await _db
            .from('transactions')
            .select('id')
            .eq('type', 'transfer')
            .eq('account_id', fromId)
            .eq('transfer_account_id', toId)
            .eq('amount', Money.toDb(amount, currency))
            .eq('occurred_on', _d(date))
            .gte('created_at', since)
            .limit(1);
        return rows.isNotEmpty;
      });

  static Future<void> deleteTransaction(Txn txn) => _guard(() async {
        await _db.from('transactions').delete().eq('id', txn.id);
        if (txn.attachmentPath != null) {
          await removeAttachment(txn.attachmentPath!);
        }
      });

  // ---------------------------------------------------------------- Attachments
  /// Uploads to attachments/<uid>/<random>.<ext> and returns the path.
  static Future<String> uploadAttachment(
    Uint8List bytes, {
    required String extension,
  }) =>
      _guard(() async {
        final ext = extension.toLowerCase().replaceAll('jpeg', 'jpg');
        final contentType = switch (ext) {
          'png' => 'image/png',
          'webp' => 'image/webp',
          'heic' => 'image/heic',
          'pdf' => 'application/pdf',
          _ => 'image/jpeg',
        };
        final rand = math.Random.secure().nextInt(1 << 31).toRadixString(36);
        final path =
            '$_uid/${DateTime.now().millisecondsSinceEpoch}-$rand.$ext';
        await _db.storage.from(_attachmentsBucket).uploadBinary(
              path,
              bytes,
              fileOptions: FileOptions(contentType: contentType),
            );
        return path;
      });

  /// Short-lived private link (10 minutes).
  static Future<String> attachmentUrl(String path) => _guard(
        () => _db.storage.from(_attachmentsBucket).createSignedUrl(path, 600),
      );

  /// Every file under the user's own folder (used by account deletion).
  static Future<void> removeAllMyAttachments() async {
    final bucket = _db.storage.from(_attachmentsBucket);
    while (true) {
      final files = await bucket.list(
          path: _uid, searchOptions: const SearchOptions(limit: 100));
      if (files.isEmpty) return;
      await bucket.remove([for (final f in files) '$_uid/${f.name}']);
      if (files.length < 100) return;
    }
  }

  static Future<void> removeAttachment(String path) async {
    try {
      await _db.storage.from(_attachmentsBucket).remove([path]);
    } catch (_) {/* file already gone */}
  }

  // ---------------------------------------------------------------- Recurring
  static Future<List<RecurringRule>> recurring() => _guard(() async {
        final rows = await _db
            .from('recurring_transactions')
            .select('*, category:transaction_categories($_categorySelect), '
                'account:accounts(name)')
            .order('next_run_date');
        return [for (final r in rows) RecurringRule.fromJson(r)];
      });

  static Future<void> saveRecurring({
    String? id,
    required TxnType type,
    required String accountId,
    required String currency,
    required double amount,
    required Frequency frequency,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    String? categoryId,
    String? description,
    String? merchant,
    String? notes,
    bool? isSubscription,
    String? subscriptionKind,
  }) =>
      _guard(() async {
        final data = <String, dynamic>{
          if (isSubscription != null) 'is_subscription': isSubscription,
          if (isSubscription != null) 'subscription_kind': isSubscription ? subscriptionKind : null,
          'type': type.name,
          'account_id': accountId,
          'amount': Money.toDb(amount, currency),
          'frequency': frequency.name,
          'category_id': categoryId,
          'description': _clean(description),
          'merchant': type == TxnType.expense ? _clean(merchant) : null,
          'notes': _clean(notes),
          if (startDate != null) 'start_date': _d(startDate),
          if (endDate != null) 'end_date': _d(endDate),
          if (endDate == null && clearEndDate) 'end_date': null,
        };
        if (id == null) {
          await _db.from('recurring_transactions').insert(data);
        } else {
          await _db.from('recurring_transactions').update(data).eq('id', id);
        }
        // Post anything already due (e.g. a start date of today).
        await _db.rpc('process_my_recurring');
      });

  static Future<void> setRecurringStatus(String id, RecurringStatus status) =>
      _guard(() async {
        await _db
            .from('recurring_transactions')
            .update({'status': status.name}).eq('id', id);
        if (status == RecurringStatus.active) {
          await _db.rpc('process_my_recurring');
        }
      });

  static Future<void> deleteRecurring(String id) => _guard(
      () => _db.from('recurring_transactions').delete().eq('id', id));

  static Future<void> processMyRecurring() =>
      _guard(() => _db.rpc('process_my_recurring'));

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
