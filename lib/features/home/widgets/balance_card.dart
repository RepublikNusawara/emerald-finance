import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/app_card.dart';
import '../../finance/data/models.dart';

/// Hero card: balance for the selected currency, other currencies listed
/// separately (never added together), and income/expense for the range.
class BalanceCard extends StatelessWidget {
  const BalanceCard({
    super.key,
    required this.data,
    required this.rangeLabel,
  });

  final DashboardData? data;
  final String rangeLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    const onHero = AppColors.white;
    final d = data;
    final others = d == null
        ? const <CurrencyAmount>[]
        : d.balances.where((b) => b.currency != d.currency).toList();

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      onTap: () => context.push(AppRoutes.accounts),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [p.heroStart, p.heroEnd],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -40,
            top: -50,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.emerald400.faded(0.10),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    s.totalBalance,
                    style: context.text.bodyMedium
                        ?.copyWith(color: onHero.faded(0.75)),
                  ),
                  const Spacer(),
                  if (d != null) _Pill(text: d.currency),
                ],
              ),
              AppSpacing.gapSm,
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  d == null || !d.hasAccounts
                      ? '—'
                      : Money.format(d.balance, d.currency),
                  style: AppTypography.amount(size: 36, color: onHero),
                ),
              ),
              AppSpacing.gapXs,
              Text(
                d == null || !d.hasAccounts
                    ? s.connectAccountsMsg
                    : others.isEmpty
                        ? s.acrossAccounts
                        : s.alsoHold(others
                            .map((b) => Money.format(b.amount, b.currency))
                            .join(' · ')),
                style: context.text.bodySmall
                    ?.copyWith(color: onHero.faded(0.7)),
              ),
              AppSpacing.gapXl,
              Row(
                children: [
                  Expanded(
                    child: _MiniStat(
                      label: s.income,
                      value: d == null
                          ? '—'
                          : Money.format(d.income, d.currency),
                      icon: Icons.south_west_rounded,
                      color: AppColors.emerald300,
                    ),
                  ),
                  AppSpacing.gapMd,
                  Expanded(
                    child: _MiniStat(
                      label: s.expenses,
                      value: d == null
                          ? '—'
                          : Money.format(d.expense, d.currency),
                      icon: Icons.north_east_rounded,
                      color: AppColors.red400,
                    ),
                  ),
                ],
              ),
              AppSpacing.gapMd,
              Row(
                children: [
                  Expanded(
                    child: _MiniStat(
                      label: s.owedToYou,
                      value: d == null ? '—' : Money.format(d.owedToMe, d.currency),
                      icon: Icons.call_received_rounded,
                      color: AppColors.emerald300,
                      onTap: () => context.push(AppRoutes.debts),
                    ),
                  ),
                  AppSpacing.gapMd,
                  Expanded(
                    child: _MiniStat(
                      label: s.youOwe,
                      value: d == null ? '—' : Money.format(d.iOwe, d.currency),
                      icon: Icons.call_made_rounded,
                      color: AppColors.amber500,
                      onTap: () => context.push(AppRoutes.debts),
                    ),
                  ),
                ],
              ),
              if (d != null && d.hasAccounts && (d.owedToMe != 0 || d.iOwe != 0)) ...[
                AppSpacing.gapSm,
                Text(
                  '${s.netWorth}: ${Money.format(d.balance + d.owedToMe - d.iOwe, d.currency)}'
                  '  (${s.netWorthNote})',
                  style: context.text.labelSmall?.copyWith(color: onHero.faded(0.75)),
                ),
              ],
              AppSpacing.gapSm,
              Text(
                rangeLabel,
                style: context.text.labelSmall
                    ?.copyWith(color: onHero.faded(0.6)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.white.faded(0.08),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.white.faded(0.10)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.faded(0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          AppSpacing.gapSm,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelSmall
                      ?.copyWith(color: AppColors.white.faded(0.65)),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: AppTypography.amount(
                      size: 16,
                      color: AppColors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return box;
    return GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: box);
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.white.faded(0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        text,
        style: context.text.labelSmall?.copyWith(color: AppColors.white),
      ),
    );
  }
}
