import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/auth_errors.dart';
import '../../../core/services/supabase_service.dart';
import 'report_models.dart';

abstract final class ReportRepository {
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

  static Future<FinancialReport> report({
    required String currency,
    required DateTime from,
    required DateTime to,
    required String bucket,
  }) =>
      _guard(() async {
        final j = await _db.rpc('financial_report', params: {
          'p_currency': currency,
          'p_from': _d(from),
          'p_to': _d(to),
          'p_bucket': bucket,
        });
        return FinancialReport.fromJson(j as Map<String, dynamic>);
      });

  static Future<List<String>> currencies() => _guard(() async {
        final j = await _db.rpc('report_currencies') as List;
        return [for (final c in j) c as String];
      });
}
