import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/auth_errors.dart';
import '../../../core/finance/money.dart';
import '../../../core/services/supabase_service.dart';
import '../../finance/data/finance_events.dart';
import 'budget_models.dart';

/// Budgets. Spending, periods and alert levels are calculated by the
/// database from personal expense transactions only.
abstract final class BudgetRepository {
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

  static Future<BudgetsOverview> overview() => _guard(() async {
        final j = await _db.rpc('budgets_overview');
        return BudgetsOverview.fromJson(j as Map<String, dynamic>);
      });

  static Future<BudgetAnalytics> analytics(String currency) => _guard(() async {
        final j = await _db.rpc('budget_analytics', params: {'p_currency': currency});
        return BudgetAnalytics.fromJson(j as Map<String, dynamic>);
      });

  static Future<void> save({
    String? id,
    required String name,
    String? categoryId,
    required double amount,
    required String currency,
    required DateTime startDate,
    DateTime? endDate,
    required BudgetRecurrence recurrence,
  }) =>
      _guard(() async {
        final row = {
          'name': name.trim(),
          'category_id': categoryId,
          'amount': Money.toDb(amount, currency),
          'currency': currency,
          'start_date': _d(startDate),
          'end_date': endDate == null ? null : _d(endDate),
          'recurrence': recurrence.name,
        };
        if (id == null) {
          await _db.from('budgets').insert(row);
        } else {
          await _db.from('budgets').update(row).eq('id', id);
        }
        FinanceEvents.instance.changed();
      });

  static Future<void> delete(String id) => _guard(() async {
        await _db.from('budgets').delete().eq('id', id);
        FinanceEvents.instance.changed();
      });
}
