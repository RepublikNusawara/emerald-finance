import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/auth_errors.dart';
import '../../../core/services/supabase_service.dart';

double _n(Object? v) => v == null ? 0 : (v is num ? v.toDouble() : double.parse('$v'));
DateTime? _day(Object? v) {
  if (v == null) return null;
  final d = DateTime.parse('$v');
  return DateTime(d.year, d.month, d.day);
}

/// Currencies shown first everywhere (Stage 11 list).
const kMainCurrencies = ['AUD', 'USD', 'IDR', 'SGD', 'EUR', 'GBP', 'JPY'];

class FxRate {
  const FxRate({required this.currency, this.rate, this.date, this.source});
  final String currency;
  final double? rate;
  final DateTime? date;
  final String? source; // ecb | manual | same
}

class FxPoint {
  const FxPoint(this.date, this.rate);
  final DateTime date;
  final double rate;
}

class ManualRate {
  const ManualRate({required this.id, required this.base, required this.quote, required this.rate, required this.date});
  final int id;
  final String base;
  final String quote;
  final double rate;
  final DateTime date;
}

class NetWorthItem {
  const NetWorthItem({required this.currency, required this.total, this.converted, this.rate, this.rateDate});
  final String currency;
  final double total;
  final double? converted;
  final double? rate;
  final DateTime? rateDate;
}

class NetWorthIn {
  const NetWorthIn({required this.base, required this.total, required this.items, required this.missing});
  final String base;
  final double total;
  final List<NetWorthItem> items;
  final List<String> missing;
}

/// Exchange rates and conversions. Conversion is always read-time: original
/// transaction amounts and currencies are never changed.
abstract final class FxRepository {
  static SupabaseClient get _db => SupabaseService.require;
  static DateTime? _lastSync;

  static String _d(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw AuthErrors.message(e);
    }
  }

  /// Fetches new market rates (ECB via Frankfurter) on the server. Cheap to
  /// call; at most once per hour per app session unless [force].
  static Future<String?> sync({bool force = false}) async {
    if (!force && _lastSync != null && DateTime.now().difference(_lastSync!) < const Duration(hours: 1)) {
      return null;
    }
    _lastSync = DateTime.now();
    try {
      final r = await _db.functions.invoke('fx-sync', body: const {});
      final data = r.data;
      return data is Map ? data['latest'] as String? : null;
    } catch (_) {
      return null; // offline or source down: existing rates keep working
    }
  }

  static Future<DateTime?> latestMarketDate() => _guard(() async {
        final j = await _db.rpc('fx_status') as Map;
        return _day(j['latest_ecb_date']);
      });

  static Future<List<FxRate>> latest(String base, List<String> quotes) => _guard(() async {
        final rows = await _db.rpc('fx_latest', params: {'p_base': base, 'p_quotes': quotes}) as List;
        return [
          for (final r in rows)
            FxRate(
              currency: r['currency'] as String,
              rate: r['rate'] == null ? null : _n(r['rate']),
              date: _day(r['date']),
              source: r['source'] as String?,
            ),
        ];
      });

  static Future<List<FxPoint>> history(String from, String to, DateTime start) => _guard(() async {
        final rows = await _db.rpc('fx_history', params: {
          'p_from': from,
          'p_to': to,
          'p_start': _d(start),
          'p_end': _d(DateTime.now()),
        }) as List;
        return [for (final r in rows) FxPoint(_day(r['date'])!, _n(r['rate']))];
      });

  /// Converted amount (rounded to the target currency), or null without a rate.
  static Future<({double amount, double rate, DateTime date, String source})?> convert(
    double amount,
    String from,
    String to, {
    DateTime? on,
  }) =>
      _guard(() async {
        final rows = await _db.rpc('fx_rate_info', params: {
          'p_from': from,
          'p_to': to,
          'p_day': _d(on ?? DateTime.now()),
        }) as List;
        if (rows.isEmpty) return null;
        final rate = _n(rows.first['rate']);
        final value = await _db.rpc('convert_amount', params: {
          'p_amount': amount.toString(),
          'p_from': from,
          'p_to': to,
          'p_day': _d(on ?? DateTime.now()),
        });
        if (value == null) return null;
        return (
          amount: _n(value),
          rate: rate,
          date: _day(rows.first['rate_date'])!,
          source: rows.first['source'] as String,
        );
      });

  static Future<NetWorthIn> netWorth(String base) => _guard(() async {
        final j = await _db.rpc('net_worth_in', params: {'p_base': base}) as Map;
        return NetWorthIn(
          base: j['base'] as String,
          total: _n(j['total']),
          items: [
            for (final i in (j['items'] as List))
              NetWorthItem(
                currency: i['currency'] as String,
                total: _n(i['total']),
                converted: i['converted'] == null ? null : _n(i['converted']),
                rate: i['rate'] == null ? null : _n(i['rate']),
                rateDate: _day(i['rate_date']),
              ),
          ],
          missing: [for (final m in (j['missing'] as List)) m as String],
        );
      });

  static Future<List<ManualRate>> manualRates() => _guard(() async {
        final uid = _db.auth.currentUser?.id;
        final rows = await _db
            .from('exchange_rates')
            .select()
            .eq('source', 'manual')
            .eq('user_id', uid ?? '')
            .order('rate_date', ascending: false)
            .limit(100);
        return [
          for (final r in rows)
            ManualRate(
              id: (r['id'] as num).toInt(),
              base: r['base'] as String,
              quote: r['quote'] as String,
              rate: _n(r['rate']),
              date: _day(r['rate_date'])!,
            ),
        ];
      });

  static Future<void> addManualRate({
    required String base,
    required String quote,
    required double rate,
    required DateTime date,
  }) =>
      _guard(() async {
        final uid = _db.auth.currentUser!.id;
        // Replace a rate for the same pair and day.
        await _db
            .from('exchange_rates')
            .delete()
            .eq('user_id', uid)
            .eq('source', 'manual')
            .eq('base', base)
            .eq('quote', quote)
            .eq('rate_date', _d(date));
        await _db.from('exchange_rates').insert({
          'user_id': uid,
          'base': base,
          'quote': quote,
          'rate': rate.toString(),
          'rate_date': _d(date),
          'source': 'manual',
        });
      });

  static Future<void> deleteManualRate(int id) =>
      _guard(() => _db.from('exchange_rates').delete().eq('id', id));
}
