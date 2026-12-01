import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/breakpoints.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/icon_badge.dart';

class _QuickItem {
  const _QuickItem(this.label, this.subtitle, this.icon, this.color, this.route);
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String route;
}

/// Shortcuts to the secondary modules. 2 columns on phones, 4 on tablets.
class QuickAccessGrid extends StatelessWidget {
  const QuickAccessGrid({super.key});

  static const _items = [
    _QuickItem('Accounts', 'Wallets & banks',
        Icons.account_balance_wallet_outlined, AppColors.emerald500, AppRoutes.accounts),
    _QuickItem('Budgets', 'Spending limits',
        Icons.donut_small_outlined, AppColors.blue500, AppRoutes.budgets),
    _QuickItem('Debts', 'Owe & owed',
        Icons.handshake_outlined, AppColors.amber500, AppRoutes.debts),
    _QuickItem('Savings', 'Goals',
        Icons.savings_outlined, AppColors.violet500, AppRoutes.savingsGoals),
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
                      Text(item.label, style: context.text.titleSmall),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(item.subtitle, style: context.text.bodySmall),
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
