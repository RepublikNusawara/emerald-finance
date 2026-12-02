import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/i18n/locale_controller.dart';
import '../../../core/i18n/strings.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/icon_badge.dart';

class _QuickItem {
  const _QuickItem(this.icon, this.color, this.route);
  final IconData icon;
  final Color color;
  final String route;

  (String, String) labels(S s) => switch (route) {
        AppRoutes.accounts => (s.accounts, s.accountsSub),
        AppRoutes.budgets => (s.budgets, s.budgetsSub),
        AppRoutes.debts => (s.debts, s.debtsSub),
        AppRoutes.subscriptions => (s.subscriptions, s.subscriptionsSub),
        AppRoutes.calendar => (s.calendarShort, s.calendarSub),
        AppRoutes.assistant => (s.aiAssistant, s.assistantSub),
        AppRoutes.currencies => (s.currencies, s.currenciesSub),
        _ => (s.savings, s.savingsSub),
      };
}

/// Shortcuts to the secondary modules. 2 columns on phones, 4 on tablets.
class QuickAccessGrid extends StatelessWidget {
  const QuickAccessGrid({super.key});

  static const _items = [
    _QuickItem(Icons.account_balance_wallet_outlined, AppColors.emerald500,
        AppRoutes.accounts),
    _QuickItem(
        Icons.donut_small_outlined, AppColors.blue500, AppRoutes.budgets),
    _QuickItem(Icons.handshake_outlined, AppColors.amber500, AppRoutes.debts),
    _QuickItem(
        Icons.savings_outlined, AppColors.violet500, AppRoutes.savingsGoals),
    _QuickItem(Icons.autorenew_rounded, AppColors.blue500, AppRoutes.subscriptions),
    _QuickItem(Icons.calendar_month_outlined, AppColors.emerald500, AppRoutes.calendar),
    _QuickItem(Icons.auto_awesome_outlined, AppColors.violet500, AppRoutes.assistant),
    _QuickItem(Icons.currency_exchange_rounded, AppColors.amber500, AppRoutes.currencies),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = Breakpoints.gridColumns(constraints.maxWidth);
        const gap = AppSpacing.md;
        final w = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in _items)
              SizedBox(
                width: w,
                child: AppCard(
                  onTap: () => context.push(item.route),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconBadge(icon: item.icon, color: item.color),
                      AppSpacing.gapMd,
                      Text(item.labels(context.s).$1,
                          style: context.text.titleSmall),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(item.labels(context.s).$2,
                          style: context.text.bodySmall),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
