import 'package:flutter/material.dart';

import '../router/app_routes.dart';

@immutable
class NavItem {
  const NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.route,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String route;
}

/// The four tab destinations. Their order matches the StatefulShellRoute
/// branches. The central "Add" action sits between index 1 and 2.
abstract final class AppNavItems {
  static const List<NavItem> tabs = [
    NavItem(
      label: 'Home',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      route: AppRoutes.home,
    ),
    NavItem(
      label: 'Activity',
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
      route: AppRoutes.activity,
    ),
    NavItem(
      label: 'Groups',
      icon: Icons.groups_outlined,
      activeIcon: Icons.groups_rounded,
      route: AppRoutes.groups,
    ),
    NavItem(
      label: 'Reports',
      icon: Icons.pie_chart_outline_rounded,
      activeIcon: Icons.pie_chart_rounded,
      route: AppRoutes.reports,
    ),
  ];

  /// Number of tabs placed before the central Add button.
  static const int addSlot = 2;
}
