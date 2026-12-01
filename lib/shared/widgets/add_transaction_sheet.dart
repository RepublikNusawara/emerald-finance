import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import 'icon_badge.dart';
import 'stage_badge.dart';
import '../../core/i18n/locale_controller.dart';

/// Opened by the central Add button. Routes to the dedicated forms.
class AddTransactionSheet extends StatelessWidget {
  const AddTransactionSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        builder: (_) => const AddTransactionSheet(),
      );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;

    void open(String route) {
      final router = GoRouter.of(context);
      Navigator.of(context).pop();
      router.push(route);
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          0,
          AppSpacing.page,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.addTransaction, style: context.text.headlineSmall),
            AppSpacing.gapXs,
            Text(
              s.chooseWhatToRecord,
              style: context.text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
            AppSpacing.gapXl,
            _Option(
              icon: Icons.south_west_rounded,
              color: p.income,
              title: s.income,
              subtitle: s.incomeSub,
              onTap: () => open(AppRoutes.addIncome),
            ),
            AppSpacing.gapMd,
            _Option(
              icon: Icons.north_east_rounded,
              color: p.expense,
              title: s.expense,
              subtitle: s.expenseSub,
              onTap: () => open(AppRoutes.addExpense),
            ),
            AppSpacing.gapLg,
            Center(
              child: StageBadge(
                stage: FeatureStage.transactions,
                label: s.savingTransactions,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surfaceMuted,
      borderRadius: AppRadius.lgAll,
      child: InkWell(
        borderRadius: AppRadius.lgAll,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              IconBadge(icon: icon, color: color, size: 48),
              AppSpacing.gapLg,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.text.titleMedium),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(subtitle, style: context.text.bodySmall),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}
