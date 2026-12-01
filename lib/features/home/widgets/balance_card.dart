import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/feature_stages.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../core/i18n/locale_controller.dart';

/// Hero card. Shows "—" until accounts are connected (no fake numbers).
class BalanceCard extends StatelessWidget {
  const BalanceCard({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const onHero = AppColors.white;
    final s = context.s;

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
                  _Pill(text: '${s.accounts} · ${s.stage(FeatureStage.accounts)}'),
                ],
              ),
              AppSpacing.gapSm,
              Text(
                '—',
                style: AppTypography.amount(size: 38, color: onHero),
              ),
              AppSpacing.gapXs,
              Text(
                s.connectAccountsMsg,
                style: context.text.bodySmall
                    ?.copyWith(color: onHero.faded(0.65)),
              ),
              AppSpacing.gapXl,
              Row(
                children: [
                  Expanded(
                    child: _MiniStat(
                      label: s.income,
                      icon: Icons.south_west_rounded,
                      color: AppColors.emerald300,
                    ),
                  ),
                  AppSpacing.gapMd,
                  Expanded(
                    child: _MiniStat(
                      label: s.expenses,
                      icon: Icons.north_east_rounded,
                      color: AppColors.red400,
                    ),
                  ),
                ],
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
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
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
                  style: context.text.labelSmall
                      ?.copyWith(color: AppColors.white.faded(0.65)),
                ),
                Text(
                  '—',
                  style: AppTypography.amount(
                    size: 16,
                    color: AppColors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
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
