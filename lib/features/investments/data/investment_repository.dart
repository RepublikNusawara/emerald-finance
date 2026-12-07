import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/auth_errors.dart';
import '../../../core/services/supabase_service.dart';
import '../../finance/data/finance_events.dart';

double _n(Object? v) => v == null ? 0 : (v is num ? v.toDouble() : double.parse('$v'));
double? _nn(Object? v) => v == null ? null : _n(v);

/// Shares per lot on the Indonesia Stock Exchange.
const kIdxLot = 100;

/// Delayed market price of one stock.
class StockQuote {
  const StockQuote({
    required this.code,
    required this.price,
    this.prevClose,
    this.name,
    this.marketTime,
    required this.fetchedAt,
  });

  factory StockQuote.fromJson(Map<String, dynamic> j) => StockQuote(
        code: (j['symbol'] as String).replaceAll('.JK', ''),
        price: _n(j['price']),
        prevClose: _nn(j['prev_close']),
        name: j['name'] as String?,
        marketTime: j['market_time'] == null ? null : DateTime.parse(j['market_time'] as String).toLocal(),
        fetchedAt: DateTime.parse(j['fetched_at'] as String).toLocal(),
      );

  final String code;
  final double price;
  final double? prevClose;
  final String? name;
  final DateTime? marketTime;
  final DateTime fetchedAt;

  /// Change since the previous close, per share.
  double? get dayChange => prevClose == null ? null : price - prevClose!;
  double? get dayChangePct => prevClose == null || prevClose == 0 ? null : (price - prevClose!) / prevClose! * 100;
}

/// One stock in the portfolio: number of shares and average buy price.
class Holding {
  const Holding({
    required this.id,
    required this.symbol,
    required this.shares,
    required this.avgPrice,
    required this.currency,
    this.notes,
    this.quote,
  });

  factory Holding.fromJson(Map<String, dynamic> j, {StockQuote? quote}) => Holding(
        id: j['id'] as String,
        symbol: j['symbol'] as String,
        shares: _n(j['shares']),
        avgPrice: _n(j['avg_price']),
        currency: (j['currency'] as String?) ?? 'IDR',
        notes: j['notes'] as String?,
        quote: quote,
      );

  final String id;
  final String symbol;
  final double shares;
  final double avgPrice;
  final String currency;
  final String? notes;
  final StockQuote? quote;

  double get lots => shares / kIdxLot;
  double get cost => shares * avgPrice;

  /// Market value; falls back to cost while no price is known.
  double get value => quote == null ? cost : shares * quote!.price;
  double get gain => value - cost;
  double get gainPct => cost == 0 ? 0 : gain / cost * 100;
  double? get dayGain => quote?.dayChange == null ? null : shares * quote!.dayChange!;
}

class Portfolio {
  const Portfolio(this.holdings, {this.missing = const [], this.priceError});

  final List<Holding> holdings;

  /// Codes for which no price could be found.
  final List<String> missing;

  /// Set when prices could not be refreshed (last known prices are shown).
  final String? priceError;

  double get cost => holdings.fold(0, (a, h) => a + h.cost);
  double get value => holdings.fold(0, (a, h) => a + h.value);
  double get gain => value - cost;
  double get gainPct => cost == 0 ? 0 : gain / cost * 100;
  double get dayGain => holdings.fold(0, (a, h) => a + (h.dayGain ?? 0));

  DateTime? get updatedAt {
    DateTime? t;
    for (final h in holdings) {
      final f = h.quote?.fetchedAt;
      if (f != null && (t == null || f.isAfter(t))) t = f;
    }
    return t;
  }
}

/// Stock holdings (IDX) with delayed prices.
abstract final class InvestmentRepository {
  static SupabaseClient get _db => SupabaseService.require;

  static Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw AuthErrors.message(e);
    }
  }

  /// Asks the server for fresh prices (cached 15 min). Returns codes without a price.
  static Future<List<String>> refreshPrices({List<String>? codes, bool force = false}) async {
    final r = await _db.functions.invoke('stock-quotes', body: {
      if (codes != null) 'symbols': codes,
      if (force) 'force': true,
    });
    final data = r.data;
    if (data is Map && data['ok'] == false) throw '${data['error']}';
    return [for (final m in (data is Map ? (data['missing'] as List? ?? const []) : const [])) '$m'];
  }

  static Future<Portfolio> load({bool refresh = true, bool force = false}) => _guard(() async {
        var missing = <String>[];
        String? priceError;
        if (refresh) {
          try {
            missing = await refreshPrices(force: force);
          } catch (e) {
            priceError = '$e';
          }
        }
        final rows = await _db.from('investment_holdings').select().order('symbol');
        final codes = [for (final r in rows) '${r['symbol']}.JK'];
        final quotes = <String, StockQuote>{};
        if (codes.isNotEmpty) {
          final qs = await _db.from('stock_quotes').select().inFilter('symbol', codes);
          for (final q in qs) {
            final sq = StockQuote.fromJson(q);
            quotes[sq.code] = sq;
          }
        }
        return Portfolio(
          [for (final r in rows) Holding.fromJson(r, quote: quotes[r['symbol']])],
          missing: missing,
          priceError: priceError,
        );
      });

  /// Looks up a code before saving. Returns null when the stock is unknown.
  static Future<StockQuote?> lookup(String code) => _guard(() async {
        final c = code.trim().toUpperCase();
        final missing = await refreshPrices(codes: [c]);
        if (missing.contains(c)) return null;
        final q = await _db.from('stock_quotes').select().eq('symbol', '$c.JK').maybeSingle();
        return q == null ? null : StockQuote.fromJson(q);
      });

  static Future<void> save({
    String? id,
    required String symbol,
    required double shares,
    required double avgPrice,
    String? notes,
  }) =>
      _guard(() async {
        final row = {
          'exchange': 'IDX',
          'symbol': symbol.trim().toUpperCase(),
          'shares': shares,
          'avg_price': avgPrice,
          'notes': notes?.trim() ?? '',
        };
        if (id == null) {
          await _db.from('investment_holdings').insert(row);
        } else {
          await _db.from('investment_holdings').update(row).eq('id', id);
        }
        FinanceEvents.instance.changed();
      });

  static Future<void> delete(String id) => _guard(() async {
        await _db.from('investment_holdings').delete().eq('id', id);
        FinanceEvents.instance.changed();
      });
}
