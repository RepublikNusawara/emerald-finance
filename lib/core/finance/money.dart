import '../constants/locale_data.dart';
import '../i18n/locale_controller.dart';

/// Currency-aware formatting & parsing. Amounts of different currencies are
/// never combined anywhere in the app — every value carries its own code.
abstract final class Money {
  /// Currencies normally shown without decimals.
  static const _zeroDecimal = {
    'IDR', 'JPY', 'KRW', 'VND', 'CLP', 'KHR', 'LAK', 'MMK', 'HUF', 'COP',
  };

  static int decimalsFor(String currency) =>
      _zeroDecimal.contains(currency) ? 0 : 2;

  static String symbolFor(String currency) =>
      LocaleData.currency(currency)?.symbol ?? currency;

  static bool get _idStyle => LocaleController.instance.value == 'id';

  /// e.g. "Rp 1.250.000", "A$1,250.50", "−Rp 20.000", "+A$5.00"
  static String format(
    num amount,
    String currency, {
    bool signed = false,
    bool hideDecimalsWhenWhole = false,
  }) {
    final decimals = decimalsFor(currency);
    final negative = amount < 0;
    final abs = amount.abs();
    final isWhole = abs == abs.roundToDouble();
    final digits = (hideDecimalsWhenWhole && isWhole) ? 0 : decimals;
    final body = _group(abs.toDouble(), digits);
    final symbol = symbolFor(currency);
    final spaced = RegExp(r'^[A-Za-z]').hasMatch(symbol) &&
        !RegExp(r'[$£€¥₹₩₫₱₦₪₺฿]$').hasMatch(symbol);
    final sign = negative ? '−' : (signed && amount > 0 ? '+' : '');
    return '$sign$symbol${spaced ? ' ' : ''}$body';
  }

  /// Short form for chart axes and tight spots: "1,2 jt", "1.2M", "850K".
  static String compact(num amount, String currency) {
    final abs = amount.abs().toDouble();
    final id = _idStyle;
    String unit = '';
    double v = abs;
    if (abs >= 1e12) {
      v = abs / 1e12;
      unit = id ? ' T' : 'T';
    } else if (abs >= 1e9) {
      v = abs / 1e9;
      unit = id ? ' M' : 'B';
    } else if (abs >= 1e6) {
      v = abs / 1e6;
      unit = id ? ' jt' : 'M';
    } else if (abs >= 1e3) {
      v = abs / 1e3;
      unit = id ? ' rb' : 'K';
    }
    final text = unit.isEmpty
        ? _group(v, 0)
        : (v >= 100 ? _group(v, 0) : _group(v, 1)).replaceAll(
            RegExp(id ? r',0$' : r'\.0$'), '');
    return '${amount < 0 ? '−' : ''}$text$unit';
  }

  static String _group(double value, int decimals) {
    final id = _idStyle;
    final thousands = id ? '.' : ',';
    final decimalSep = id ? ',' : '.';
    final fixed = value.toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final intPart = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      final fromEnd = intPart.length - i;
      buf.write(intPart[i]);
      if (fromEnd > 1 && fromEnd % 3 == 1) buf.write(thousands);
    }
    return decimals > 0 ? '$buf$decimalSep${parts[1]}' : buf.toString();
  }

  /// One number's magnitude (always ≥ 0), e.g. "1.250.000", "1,250.50".
  /// Returns null when the term has no digits.
  static double? _term(String raw, String currency) {
    var s = raw.replaceAll(RegExp(r'[^\d.,]'), '');
    if (s.isEmpty) return null;
    if (decimalsFor(currency) == 0) {
      s = s.replaceAll(RegExp(r'[.,]'), '');
    } else {
      final lastDot = s.lastIndexOf('.');
      final lastComma = s.lastIndexOf(',');
      final decimalIdx = lastDot > lastComma ? lastDot : lastComma;
      if (decimalIdx >= 0 && s.length - decimalIdx - 1 <= 2) {
        final intPart = s.substring(0, decimalIdx).replaceAll(RegExp(r'[.,]'), '');
        s = '$intPart.${s.substring(decimalIdx + 1)}';
      } else {
        s = s.replaceAll(RegExp(r'[.,]'), '');
      }
    }
    final v = double.tryParse(s);
    if (v == null) return null;
    final factor = decimalsFor(currency) == 0 ? 1 : 100;
    return (v * factor).roundToDouble() / factor;
  }

  /// Evaluates a calculator expression with +, −, × and ÷, e.g.
  /// "100.000 + 50.000 - 20.000", "50 x 3", "1.000 : 4", "100+50x2".
  /// Multiply/divide bind tighter than add/subtract. "x"/"X"/"*" mean ×;
  /// ":"/"/" mean ÷. A single number is a one-term expression. Returns the
  /// signed total, or null when nothing parseable is present or on divide by
  /// zero. Does not enforce a positive result — callers decide (see [parse]).
  static double? evaluate(String input, String currency) {
    // Normalise operator spellings to + - * /.
    final norm = input
        .trim()
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll(RegExp(r'[xX]'), '*')
        .replaceAll(':', '/');
    if (norm.isEmpty) return null;

    final nums = <double>[];
    final ops = <String>[];
    final buf = StringBuffer();
    int sign = 1;
    bool haveDigits = false;

    for (final ch in norm.split('')) {
      if (ch == '+' || ch == '-' || ch == '*' || ch == '/') {
        if (!haveDigits) {
          // Operand expected → treat as a unary sign (only − matters).
          if (ch == '-') sign = -sign;
          continue;
        }
        final v = _term(buf.toString(), currency);
        if (v == null) return null;
        nums.add(sign * v);
        ops.add(ch);
        buf.clear();
        haveDigits = false;
        sign = 1;
      } else if (ch == ' ') {
        continue;
      } else {
        buf.write(ch);
        if (RegExp(r'\d').hasMatch(ch)) haveDigits = true;
      }
    }
    if (haveDigits) {
      final v = _term(buf.toString(), currency);
      if (v == null) return null;
      nums.add(sign * v);
    }
    // Drop any trailing operators (expression still being typed).
    while (ops.length >= nums.length && ops.isNotEmpty) {
      ops.removeLast();
    }
    if (nums.isEmpty) return null;

    // Pass 1: × and ÷ (left to right).
    final vals = <double>[nums.first];
    final addOps = <String>[];
    for (var k = 0; k < ops.length; k++) {
      final op = ops[k];
      final n = nums[k + 1];
      if (op == '*') {
        vals[vals.length - 1] *= n;
      } else if (op == '/') {
        if (n == 0) return null;
        vals[vals.length - 1] /= n;
      } else {
        addOps.add(op);
        vals.add(n);
      }
    }
    // Pass 2: + and − (numbers already carry their own sign).
    var total = vals.first;
    for (var j = 0; j < addOps.length; j++) {
      total += (addOps[j] == '-' ? -vals[j + 1] : vals[j + 1]);
    }

    final factor = decimalsFor(currency) == 0 ? 1 : 100;
    return (total * factor).roundToDouble() / factor;
  }

  /// Parses a user-entered amount. Accepts plain numbers ("1.250.000",
  /// "1,250.50") and add/subtract expressions ("100+50-20"), which are summed
  /// automatically. Returns null when the result is not a valid positive amount.
  static double? parse(String input, String currency) {
    final v = evaluate(input, currency);
    if (v == null || v <= 0) return null;
    return v;
  }

  /// Exact decimal string for the database (numeric column). Amounts are
  /// rounded to the currency's minor unit here and never summed client-side.
  static String toDb(double amount, String currency) =>
      amount.toStringAsFixed(decimalsFor(currency) == 0 ? 0 : 2);

  /// Plain editable text for an existing amount (no symbol).
  static String toInput(num amount, String currency) =>
      _group(amount.toDouble(), decimalsFor(currency) == 0 ? 0 : 2)
          .replaceAll(RegExp(_idStyle ? r',00$' : r'\.00$'), '');
}
