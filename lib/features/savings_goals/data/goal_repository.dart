import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/auth_errors.dart';
import '../../../core/finance/money.dart';
import '../../../core/services/supabase_service.dart';
import '../../finance/data/finance_events.dart';

double _n(Object? v) => v == null ? 0 : (v is num ? v.toDouble() : double.parse('$v'));
DateTime? _day(Object? v) {
  if (v == null) return null;
  final d = DateTime.parse('$v');
  return DateTime(d.year, d.month, d.day);
}

class SavingsGoal {
  const SavingsGoal({
    required this.id,
    required this.name,
    required this.target,
    required this.currency,
    this.targetDate,
    this.icon,
    this.colorSlot,
    this.notes,
    required this.archived,
    required this.saved,
    required this.remaining,
    required this.pct,
    required this.contributionCount,
    this.monthlyNeeded,
  });

  factory SavingsGoal.fromJson(Map<String, dynamic> j) => SavingsGoal(
        id: j['id'] as String,
        name: j['name'] as String,
        target: _n(j['target_amount']),
        currency: j['currency'] as String,
        targetDate: _day(j['target_date']),
        icon: j['icon'] as String?,
        colorSlot: (j['color_slot'] as num?)?.toInt(),
        notes: j['notes'] as String?,
        archived: j['is_archived'] == true,
        saved: _n(j['saved']),
        remaining: _n(j['remaining']),
        pct: _n(j['pct']),
        contributionCount: (j['contribution_count'] as num?)?.toInt() ?? 0,
        monthlyNeeded: j['monthly_needed'] == null ? null : _n(j['monthly_needed']),
      );

  final String id;
  final String name;
  final double target;
  final String currency;
  final DateTime? targetDate;
  final String? icon;
  final int? colorSlot;
  final String? notes;
  final bool archived;
  final double saved;
  final double remaining;
  final double pct;
  final int contributionCount;
  final double? monthlyNeeded;

  bool get reached => saved >= target;
}

class Contribution {
  const Contribution({required this.id, required this.amount, required this.date, this.note});
  final String id;
  final double amount;
  final DateTime date;
  final String? note;
}

/// Savings goals with a contribution history (deposits and withdrawals).
/// The saved balance is the sum of contributions, calculated in the database.
abstract final class GoalRepository {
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

  static Future<List<SavingsGoal>> goals() => _guard(() async {
        final rows = await _db
            .from('savings_goal_balances')
            .select()
            .order('is_archived')
            .order('target_date', ascending: true, nullsFirst: false)
            .order('created_at');
        return [for (final r in rows) SavingsGoal.fromJson(r)];
      });

  static Future<SavingsGoal> goal(String id) => _guard(() async {
        final r = await _db.from('savings_goal_balances').select().eq('id', id).single();
        return SavingsGoal.fromJson(r);
      });

  static Future<List<Contribution>> contributions(String goalId) => _guard(() async {
        final rows = await _db
            .from('goal_contributions')
            .select()
            .eq('goal_id', goalId)
            .order('contributed_on', ascending: false)
            .order('created_at', ascending: false);
        return [
          for (final r in rows)
            Contribution(
              id: r['id'] as String,
              amount: _n(r['amount']),
              date: _day(r['contributed_on'])!,
              note: r['note'] as String?,
            ),
        ];
      });

  static Future<String> save({
    String? id,
    required String name,
    required double target,
    required String currency,
    DateTime? targetDate,
    int? colorSlot,
    String? notes,
    double initialBalance = 0,
  }) =>
      _guard(() async {
        final row = {
          'name': name.trim(),
          'target_amount': Money.toDb(target, currency),
          'currency': currency,
          'target_date': targetDate == null ? null : _d(targetDate),
          'color_slot': colorSlot,
          'notes': (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
        };
        String gid;
        if (id == null) {
          final r = await _db.from('savings_goals').insert(row).select('id').single();
          gid = r['id'] as String;
          if (initialBalance > 0) {
            await _db.from('goal_contributions').insert({
              'goal_id': gid,
              'amount': Money.toDb(initialBalance, currency),
              'note': 'Starting balance',
            });
          }
        } else {
          await _db.from('savings_goals').update(row).eq('id', id);
          gid = id;
        }
        FinanceEvents.instance.changed();
        return gid;
      });

  static Future<void> setArchived(String id, bool archived) => _guard(() async {
        await _db.from('savings_goals').update({'is_archived': archived}).eq('id', id);
        FinanceEvents.instance.changed();
      });

  static Future<void> delete(String id) => _guard(() async {
        await _db.from('savings_goals').delete().eq('id', id);
        FinanceEvents.instance.changed();
      });

  static Future<void> addContribution({
    required String goalId,
    required double amount,
    required String currency,
    required DateTime date,
    String? note,
  }) =>
      _guard(() async {
        await _db.from('goal_contributions').insert({
          'goal_id': goalId,
          'amount': Money.toDb(amount, currency),
          'contributed_on': _d(date),
          'note': (note == null || note.trim().isEmpty) ? null : note.trim(),
        });
        FinanceEvents.instance.changed();
      });

  static Future<void> deleteContribution(String id) => _guard(() async {
        await _db.from('goal_contributions').delete().eq('id', id);
        FinanceEvents.instance.changed();
      });
}
