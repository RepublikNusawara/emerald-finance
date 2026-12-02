import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/auth_errors.dart';
import '../../../core/finance/money.dart';
import '../../../core/services/supabase_service.dart';
import '../../finance/data/finance_events.dart';
import '../../finance/data/finance_repository.dart';
import 'debt_models.dart';

/// Personal debts & lending. Outstanding balances, status and over-payment
/// checks live in the database (view + triggers); this class only reads and
/// writes rows. Personal debts are separate from group settlements.
abstract final class DebtRepository {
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

  static void _changed() {
    // Also refreshes cached account balances (FinanceStore listens).
    FinanceEvents.instance.changed();
  }

  static Future<List<Debt>> debts() => _guard(() async {
        final rows = await _db
            .from('debt_balances')
            .select()
            .order('due_date', ascending: true, nullsFirst: false)
            .order('created_at', ascending: false);
        return [for (final r in rows) Debt.fromJson(r)];
      });

  static Future<Debt> debt(String id) => _guard(() async {
        final r = await _db.from('debt_balances').select().eq('id', id).single();
        return Debt.fromJson(r);
      });

  static Future<DebtsOverview> overview() => _guard(() async {
        final j = await _db.rpc('debts_overview');
        return DebtsOverview.fromJson(j as Map<String, dynamic>);
      });

  static Future<List<DebtPayment>> payments(String debtId) => _guard(() async {
        final rows = await _db
            .from('debt_payments')
            .select()
            .eq('debt_id', debtId)
            .order('paid_on', ascending: false)
            .order('created_at', ascending: false);
        return [for (final r in rows) DebtPayment.fromJson(r)];
      });

  static Future<List<DebtMovement>> movements(String accountId) => _guard(() async {
        final rows = await _db
            .from('debt_movements')
            .select()
            .eq('account_id', accountId)
            .order('occurred_on', ascending: false)
            .limit(50);
        return [for (final r in rows) DebtMovement.fromJson(r)];
      });

  static Future<String> save({
    String? id,
    required DebtDirection direction,
    required String person,
    String? contact,
    required double amount,
    required String currency,
    required DateTime borrowedOn,
    DateTime? dueDate,
    String? description,
    String? notes,
    String? attachmentPath,
    String? accountId,
    int? remindDaysBefore,
    String? clientRef,
  }) =>
      _guard(() async {
        String? nn(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
        final row = <String, dynamic>{
          'counterparty': person.trim(),
          'contact': nn(contact),
          'amount': Money.toDb(amount, currency),
          'currency': currency,
          'borrowed_on': _d(borrowedOn),
          'due_date': dueDate == null ? null : _d(dueDate),
          'description': nn(description),
          'note': nn(notes),
          'attachment_path': attachmentPath,
          'account_id': accountId,
          'remind_days_before': dueDate == null ? null : remindDaysBefore,
        };
        String newId;
        if (id == null) {
          row['direction'] = direction.db;
          if (clientRef != null) row['client_ref'] = clientRef;
          try {
            final r = await _db.from('debts').insert(row).select('id').single();
            newId = r['id'] as String;
          } on PostgrestException catch (e) {
            // A retried save with the same client_ref: return the existing record.
            if (e.code == '23505' && clientRef != null) {
              final r = await _db.from('debts').select('id').eq('client_ref', clientRef).single();
              newId = r['id'] as String;
            } else {
              rethrow;
            }
          }
        } else {
          await _db.from('debts').update(row).eq('id', id);
          newId = id;
        }
        _changed();
        return newId;
      });

  static Future<void> delete(Debt d) => _guard(() async {
        await _db.from('debts').delete().eq('id', d.id);
        if (d.attachmentPath != null) await FinanceRepository.removeAttachment(d.attachmentPath!);
        _changed();
      });

  static Future<void> savePayment({
    String? id,
    required String debtId,
    required double amount,
    required String currency,
    required DateTime paidOn,
    String? accountId,
    String? note,
    String? clientRef,
  }) =>
      _guard(() async {
        final row = <String, dynamic>{
          'debt_id': debtId,
          'amount': Money.toDb(amount, currency),
          'paid_on': _d(paidOn),
          'account_id': accountId,
          'note': (note == null || note.trim().isEmpty) ? null : note.trim(),
        };
        if (id == null) {
          if (clientRef != null) row['client_ref'] = clientRef;
          try {
            await _db.from('debt_payments').insert(row);
          } on PostgrestException catch (e) {
            if (!(e.code == '23505' && clientRef != null)) rethrow;  // duplicate retry: already saved
          }
        } else {
          await _db.from('debt_payments').update(row).eq('id', id);
        }
        _changed();
      });

  static Future<void> deletePayment(String id) => _guard(() async {
        await _db.from('debt_payments').delete().eq('id', id);
        _changed();
      });
}
