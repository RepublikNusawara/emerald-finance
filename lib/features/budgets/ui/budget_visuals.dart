import 'package:flutter/material.dart';

import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/i18n/strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../../finance/ui/finance_visuals.dart';
import '../data/budget_models.dart';

abstract final class BudgetVisuals {
  static String title(S s, Budget b) =>
      b.name ??
      (b.categoryId == null
          ? s.allExpenses
          : FinanceVisuals.categoryName(s, slug: b.categorySlug, name: b.categoryName));

  static String scope(S s, Budget b) => b.categoryId == null
      ? s.allExpenses
      : FinanceVisuals.categoryName(s, slug: b.categorySlug, name: b.categoryName);

  static IconData icon(Budget b) =>
      b.categoryId == null ? Icons.account_balance_wallet_outlined : FinanceVisuals.categoryIcon(b.categoryIcon);

  static String recurrenceName(S s, BudgetRecurrence r) => switch (r) {
        BudgetRecurrence.none => s.brOnce,
        BudgetRecurrence.weekly => s.brWeekly,
        BudgetRecurrence.monthly => s.brMonthly,
        BudgetRecurrence.yearly => s.brYearly,
      };

  static String alertLabel(S s, BudgetAlert a) => switch (a) {
        BudgetAlert.p80 => s.alert80,
        BudgetAlert.p90 => s.alert90,
        BudgetAlert.reached => s.alert100,
        BudgetAlert.exceeded => s.alertExceeded,
      };

  static IconData alertIcon(BudgetAlert a) => switch (a) {
        BudgetAlert.p80 => Icons.info_outline_rounded,
        BudgetAlert.p90 => Icons.warning_amber_rounded,
        BudgetAlert.reached => Icons.report_outlined,
        BudgetAlert.exceeded => Icons.error_outline_rounded,
      };

  /// Under 80% primary, 80–99% warning, 100%+ expense.
  static Color levelColor(BuildContext context, Budget b) {
    final p = context.palette;
    return switch (b.alert) {
      null => context.colors.primary,
      BudgetAlert.p80 || BudgetAlert.p90 => p.warning,
      _ => p.expense,
    };
  }

  static String periodText(S s, Budget b) {
    if (b.state == BudgetState.upcoming) return s.startsOn(DateLabels.short(b.startDate, s));
    if (b.state == BudgetState.ended) return s.endedOn(DateLabels.short(b.endDate ?? b.startDate, s));
    final range = '${DateLabels.short(b.periodStart!, s)} – ${DateLabels.short(b.periodEnd!, s)}';
    final days = b.daysLeft ?? 0;
    return '$range · ${days <= 0 ? s.lastDay : s.daysLeftN(days)}';
  }
}

/// Budget row with a progress bar, spent/limit and alert badge.
class BudgetProgressTile extends StatelessWidget {
  const BudgetProgressTile({super.key, required this.budget, this.onTap});

  final Budget budget;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final b = budget;
    final color = BudgetVisuals.levelColor(context, b);
    final catColor = b.categoryColor == null ? context.colors.primary : FinanceVisuals.slotColor(context, b.categoryColor);
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBadge(icon: BudgetVisuals.icon(b), color: catColor, size: 36),
              AppSpacing.gapMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(BudgetVisuals.title(s, b),
                        style: context.text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '${BudgetVisuals.recurrenceName(s, b.recurrence)} · ${BudgetVisuals.periodText(s, b)}',
                      style: context.text.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (b.isActive)
                Text(
                  '${(b.pct ?? 0).toStringAsFixed((b.pct ?? 0) % 1 == 0 ? 0 : 1)}%',
                  style: context.text.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w700),
                ),
            ],
          ),
          if (b.isActive) ...[
            AppSpacing.gapMd,
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: b.progress,
                minHeight: 8,
                color: color,
                backgroundColor: p.surfaceMuted,
              ),
            ),
            AppSpacing.gapSm,
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.spentOf(Money.format(b.spent ?? 0, b.currency), Money.format(b.amount, b.currency)),
                    style: context.text.bodySmall,
                  ),
                ),
                Text(
                  b.remaining >= 0
                      ? s.leftAmount(Money.format(b.remaining, b.currency))
                      : s.overAmount(Money.format(-b.remaining, b.currency)),
                  style: context.text.bodySmall?.copyWith(
                    color: b.remaining >= 0 ? null : p.expense,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            if (b.alert != null) ...[
              AppSpacing.gapSm,
              Row(
                children: [
                  Icon(BudgetVisuals.alertIcon(b.alert!), size: 16, color: color),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      BudgetVisuals.alertLabel(s, b.alert!),
                      style: context.text.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ],
          ] else ...[
            AppSpacing.gapSm,
            Text(s.budgetLimitOf(Money.format(b.amount, b.currency)), style: context.text.bodySmall),
          ],
        ],
      ),
    );
  }
}
