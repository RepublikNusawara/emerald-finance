import 'package:flutter/material.dart';

import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/utils/date_labels.dart';
import '../../profile/data/profile_controller.dart';
import '../data/fx_repository.dart';

/// "≈ AUD 12.34 · rate 0.0000891 (ECB, 2 Dec)" in the user's base currency.
/// The original amount is shown elsewhere and never changed.
class ConvertedAmount extends StatelessWidget {
  const ConvertedAmount({super.key, required this.amount, required this.currency, required this.date});

  final double amount;
  final String currency;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final base = ProfileController.instance.profile?.currency;
    if (base == null || base == currency) return const SizedBox.shrink();
    final s = context.s;
    return FutureBuilder(
      future: FxRepository.convert(amount, currency, base, on: date),
      builder: (context, snap) {
        final r = snap.data;
        if (snap.connectionState != ConnectionState.done) return const SizedBox(height: 18);
        final style = context.text.bodySmall?.copyWith(color: context.palette.textSecondary);
        if (r == null) return Text(s.noRateFor(currency, base), style: style, textAlign: TextAlign.center);
        return Text(
          '≈ ${Money.format(r.amount, base)} · ${s.rateUsed(_rate(r.rate), r.source == 'manual' ? s.manualRate : 'ECB', DateLabels.short(r.date, s))}',
          style: style,
          textAlign: TextAlign.center,
        );
      },
    );
  }

  static String _rate(double v) {
    if (v >= 100) return v.toStringAsFixed(2);
    if (v >= 1) return v.toStringAsFixed(4);
    return v.toStringAsPrecision(4);
  }
}
