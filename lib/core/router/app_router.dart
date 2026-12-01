import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/accounts/accounts_page.dart';
import '../../features/activity/activity_page.dart';
import '../../features/budgets/budgets_page.dart';
import '../../features/debts/debts_page.dart';
import '../../features/groups/group_details_page.dart';
import '../../features/groups/groups_page.dart';
import '../../features/home/home_page.dart';
import '../../features/notifications/notifications_page.dart';
import '../../features/profile/profile_page.dart';
import '../../features/reports/reports_page.dart';
import '../../features/savings_goals/savings_goals_page.dart';
import '../../features/settings/settings_page.dart';
import '../../features/transactions/add_expense_page.dart';
import '../../features/transactions/add_income_page.dart';
import '../../shared/widgets/app_shell.dart';
import 'app_routes.dart';

final GlobalKey<NavigatorState> rootNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'root');

GoRoute _page(String path, Widget Function(GoRouterState) build) => GoRoute(
      path: path,
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => build(state),
    );

final GoRouter appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: AppRoutes.home,
  routes: [
    // Tabs keep their own navigation stack & scroll state.
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          AppShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(
            path: AppRoutes.home,
            builder: (context, state) => const HomePage(),
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: AppRoutes.activity,
            builder: (context, state) => const ActivityPage(),
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: AppRoutes.groups,
            builder: (context, state) => const GroupsPage(),
            routes: [
              GoRoute(
                path: AppRoutes.groupDetailsSegment,
                parentNavigatorKey: rootNavigatorKey,
                builder: (context, state) => GroupDetailsPage(
                  groupId: state.pathParameters['groupId'] ?? '',
                ),
              ),
            ],
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: AppRoutes.reports,
            builder: (context, state) => const ReportsPage(),
          ),
        ]),
      ],
    ),

    // Full-screen pages (pushed above the shell).
    _page(AppRoutes.addIncome, (_) => const AddIncomePage()),
    _page(AppRoutes.addExpense, (_) => const AddExpensePage()),
    _page(AppRoutes.accounts, (_) => const AccountsPage()),
    _page(AppRoutes.budgets, (_) => const BudgetsPage()),
    _page(AppRoutes.debts, (_) => const DebtsPage()),
    _page(AppRoutes.savingsGoals, (_) => const SavingsGoalsPage()),
    _page(AppRoutes.notifications, (_) => const NotificationsPage()),
    _page(AppRoutes.profile, (_) => const ProfilePage()),
    _page(AppRoutes.settings, (_) => const SettingsPage()),
  ],
);
