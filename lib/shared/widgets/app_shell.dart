import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/navigation/nav_items.dart';
import '../../core/theme/app_palette.dart';
import 'add_action_button.dart';
import 'add_transaction_sheet.dart';
import 'app_bottom_nav.dart';
import '../../core/i18n/locale_controller.dart';

/// Root layout for the tab pages. Bottom bar on phones, side rail on
/// tablets / desktop — both driven by the same [AppNavItems].
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onTab(int index) => navigationShell.goBranch(
        index,
        initialLocation: index == navigationShell.currentIndex,
      );

  @override
  Widget build(BuildContext context) {
    final onAdd = () => AddTransactionSheet.show(context);

    if (Breakpoints.useRail(context)) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              backgroundColor: context.palette.surface,
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: _onTab,
              labelType: NavigationRailLabelType.all,
              indicatorColor: context.colors.primary.withAlpha(30),
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: AddActionButton(
                  onPressed: onAdd,
                  size: 52,
                  tooltip: context.s.addTransaction,
                ),
              ),
              destinations: [
                for (final item in AppNavItems.tabs)
                  NavigationRailDestination(
                    icon: Icon(item.icon),
                    selectedIcon:
                        Icon(item.activeIcon, color: context.colors.primary),
                    label: Text(item.label(context.s)),
                  ),
              ],
            ),
            VerticalDivider(width: 1, color: context.palette.border),
            Expanded(child: navigationShell),
          ],
        ),
      );
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: AppBottomNav(
        currentIndex: navigationShell.currentIndex,
        onDestinationSelected: _onTab,
        onAddPressed: onAdd,
      ),
    );
  }
}
