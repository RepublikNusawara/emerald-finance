import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/auth_errors.dart';
import '../../../core/services/supabase_service.dart';
import '../../finance/data/finance_events.dart';

double _n(Object? v) => v == null ? 0 : (v is num ? v.toDouble() : double.parse('$v'));
double? _nn(Object? v) => v == null ? null : _n(v);

/// Shares per lot on the Indonesia Stock Exchange.
const kIdxLot = 100;

/// Stock exchanges with automatic prices.
enum StockExchange {
  idx('IDX', 'IDR', 100),
  asx('ASX', 'AUD', 1),
  us('US', 'USD', 1),

  /// Gold in grams; its currency comes from the account (symbol XAU + ccy).
  gold('GOLD', 'USD', 1);

  const StockExchange(this.db, this.currency, this.lot);

  /// Real stock exchanges (gold excluded).
  static const stocks = [StockExchange.idx, StockExchange.asx, StockExchange.us];

  final String db;

  /// Trading currency (for gold: see [Holding.currency]).
  final String currency;

  /// Shares per trading unit (IDX trades in lots of 100).
  final int lot;

  bool get usesLots => lot > 1;

  static StockExchange? parse(String? v) => switch (v) {
        'IDX' => StockExchange.idx,
        'ASX' => StockExchange.asx,
        'US' => StockExchange.us,
        'GOLD' => StockExchange.gold,
        _ => null,
      };

  /// Symbol used by the price provider (and as key of stock_quotes).
  String quoteSymbol(String code) => switch (this) {
        StockExchange.idx => '$code.JK',
        StockExchange.asx => '$code.AX',
        StockExchange.us => code.replaceAll('.', '-'),
        StockExchange.gold => '$code.G',
      };
}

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
        code: j['symbol'] as String,
        price: _n(j['price']),
        prevClose: _nn(j['prev_close']),
        name: j['name'] as String?,
        marketTime: j['market_time'] == null ? null : DateTime.parse(j['market_time'] as String).toLocal(),
        fetchedAt: DateTime.parse(j['fetched_at'] as String).toLocal(),
      );

  /// Provider symbol, e.g. BBCA.JK.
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
    required this.exchange,
    required this.symbol,
    this.accountId,
    required this.shares,
    required this.avgPrice,
    required this.currency,
    this.notes,
    this.quote,
  });

  factory Holding.fromJson(Map<String, dynamic> j, {StockQuote? quote}) => Holding(
        id: j['id'] as String,
        exchange: StockExchange.parse(j['exchange'] as String?) ?? StockExchange.idx,
        symbol: j['symbol'] as String,
        accountId: j['account_id'] as String?,
        shares: _n(j['shares']),
        avgPrice: _n(j['avg_price']),
        currency: (j['currency'] as String?) ?? 'IDR',
        notes: j['notes'] as String?,
        quote: quote,
      );

  final String id;
  final StockExchange exchange;
  final String symbol;
  final String? accountId;
  final double shares;
  final double avgPrice;
  final String currency;
  final String? notes;
  final StockQuote? quote;

  String get quoteSymbol => exchange.quoteSymbol(symbol);

  /// Lots on IDX, shares elsewhere.
  double get units => shares / exchange.lot;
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

  /// Currencies present, in a stable order (IDR, AUD, USD, then others).
  List<String> get currencies {
    final all = {for (final h in holdings) h.currency};
    const first = ['IDR', 'AUD', 'USD'];
    return [
      for (final c in first)
        if (all.contains(c)) c,
      for (final c in all.toList()..sort())
        if (!first.contains(c)) c,
    ];
  }

  Iterable<Holding> _in(String cur) => holdings.where((h) => h.currency == cur);
  double cost(String cur) => _in(cur).fold(0, (a, h) => a + h.cost);
  double value(String cur) => _in(cur).fold(0, (a, h) => a + h.value);
  double gain(String cur) => value(cur) - cost(cur);
  double gainPct(String cur) => cost(cur) == 0 ? 0 : gain(cur) / cost(cur) * 100;
  double dayGain(String cur) => _in(cur).fold(0, (a, h) => a + (h.dayGain ?? 0));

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
  static Future<List<String>> refreshPrices({List<(StockExchange, String)>? items, bool force = false}) async {
    final r = await _db.functions.invoke('stock-quotes', body: {
      if (items != null) 'items': [for (final i in items) {'exchange': i.$1.db, 'symbol': i.$2}],
      if (force) 'force': true,
    });
    final data = r.data;
    if (data is Map && data['ok'] == false) throw '${data['error']}';
    // New prices change investment account balances.
    if (data is Map && ((data['refreshed'] as num?) ?? 0) > 0) FinanceEvents.instance.changed();
    return [for (final m in (data is Map ? (data['missing'] as List? ?? const []) : const [])) '$m'];
  }

  /// Refreshes prices quietly (e.g. before showing account balances).
  static Future<void> refreshQuietly() async {
    try {
      await refreshPrices();
    } catch (_) {/* last known prices stay */}
  }

  static Future<Portfolio> load({bool refresh = true, bool force = false, String? accountId}) => _guard(() async {
        var missing = <String>[];
        String? priceError;
        if (refresh) {
          try {
            missing = await refreshPrices(force: force);
          } catch (e) {
            priceError = '$e';
          }
        }
        var q = _db.from('investment_holdings').select();
        if (accountId != null) q = q.eq('account_id', accountId);
        final rows = await q.order('symbol');
        final codes = [
          for (final r in rows)
            (StockExchange.parse(r['exchange'] as String?) ?? StockExchange.idx).quoteSymbol(r['symbol'] as String),
        ];
        final quotes = <String, StockQuote>{};
        if (codes.isNotEmpty) {
          final qs = await _db.from('stock_quotes').select().inFilter('symbol', codes);
          for (final q in qs) {
            final sq = StockQuote.fromJson(q);
            quotes[sq.code] = sq;
          }
        }
        return Portfolio(
          [
            for (final r in rows)
              Holding.fromJson(r,
                  quote: quotes[(StockExchange.parse(r['exchange'] as String?) ?? StockExchange.idx)
                      .quoteSymbol(r['symbol'] as String)]),
          ],
          missing: missing,
          priceError: priceError,
        );
      });

  /// Looks up a code before saving. Returns null when the stock is unknown.
  static Future<StockQuote?> lookup(StockExchange ex, String code) => _guard(() async {
        final c = code.trim().toUpperCase();
        final missing = await refreshPrices(items: [(ex, c)]);
        if (missing.contains('${ex.db}:$c')) return null;
        final q = await _db.from('stock_quotes').select().eq('symbol', ex.quoteSymbol(c)).maybeSingle();
        return q == null ? null : StockQuote.fromJson(q);
      });

  static Future<void> save({
    String? id,
    required StockExchange exchange,
    required String symbol,
    String? accountId,
    required double shares,
    required double avgPrice,
    String? notes,
  }) =>
      _guard(() async {
        final row = {
          'exchange': exchange.db,
          'symbol': symbol.trim().toUpperCase(),
          'account_id': accountId,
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

  /// Gold of one gold account: one holding (grams + average price per gram).
  static Future<Holding?> goldOf(String accountId) => _guard(() async {
        final r = await _db
            .from('investment_holdings')
            .select()
            .eq('account_id', accountId)
            .eq('exchange', 'GOLD')
            .maybeSingle();
        return r == null ? null : Holding.fromJson(r);
      });

  /// Creates or updates the gold of a gold account. [grams] 0 removes it.
  static Future<void> saveGold({
    required String accountId,
    required String currency,
    required double grams,
    required double totalCost,
  }) =>
      _guard(() async {
        final existing = await _db
            .from('investment_holdings')
            .select('id')
            .eq('account_id', accountId)
            .eq('exchange', 'GOLD');
        if (grams <= 0) {
          for (final r in existing) {
            await _db.from('investment_holdings').delete().eq('id', r['id'] as String);
          }
        } else {
          final row = {
            'exchange': 'GOLD',
            'symbol': 'XAU$currency',
            'account_id': accountId,
            'shares': grams,
            'avg_price': totalCost / grams,
          };
          if (existing.isEmpty) {
            await _db.from('investment_holdings').insert(row);
          } else {
            await _db.from('investment_holdings').update(row).eq('id', existing.first['id'] as String);
          }
          try {
            await refreshPrices(items: [(StockExchange.gold, 'XAU$currency')]);
          } catch (_) {/* shown at cost until a price arrives */}
        }
        FinanceEvents.instance.changed();
      });

  static Future<void> delete(String id) => _guard(() async {
        await _db.from('investment_holdings').delete().eq('id', id);
        FinanceEvents.instance.changed();
      });
}
