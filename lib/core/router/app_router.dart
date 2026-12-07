import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/accounts/accounts_page.dart';
import '../../features/auth/forgot_password_page.dart';
import '../../features/auth/login_page.dart';
import '../../features/auth/register_page.dart';
import '../../features/auth/reset_password_page.dart';
import '../../features/activity/activity_page.dart';
import '../../features/budgets/budgets_page.dart';
import '../../features/debts/debts_page.dart';
import '../../features/groups/group_details_page.dart';
import '../../features/groups/groups_page.dart';
import '../../features/assistant/assistant_page.dart';
import '../../features/calendar/calendar_page.dart';
import '../../features/currencies/currencies_page.dart';
import '../../features/subscriptions/subscriptions_page.dart';
import '../../features/groups/join_group_page.dart';
import '../../features/home/home_page.dart';
import '../../features/notifications/notifications_page.dart';
import '../../features/profile/change_password_page.dart';
import '../../features/profile/edit_profile_page.dart';
import '../../features/profile/profile_page.dart';
import '../../features/investments/portfolio_page.dart';
import '../../features/recurring/recurring_page.dart';
import '../../features/reports/reports_page.dart';
import '../../features/savings_goals/savings_goals_page.dart';
import '../../features/settings/settings_page.dart';
import '../../features/transactions/add_expense_page.dart';
import '../../features/transactions/add_income_page.dart';
import '../../features/transactions/add_transfer_page.dart';
import '../../shared/widgets/app_shell.dart';
import '../auth/auth_controller.dart';
import '../auth/session_prefs.dart';
import 'app_routes.dart';

final GlobalKey<NavigatorState> rootNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'root');

GoRoute _page(String path, Widget Function(GoRouterState) build) => GoRoute(
      path: path,
      parentNavigatorKey: rootNavigatorKey,
      builder: (context, state) => build(state),
    );

/// Auth guard: public pages for guests, everything else needs a session.
String? _guard(BuildContext context, GoRouterState state) {
  final auth = AuthController.instance;
  if (!auth.isConfigured) return null; // UI-only build (no backend).

  final loc = state.matchedLocation;
  final isPublic = AppRoutes.publicRoutes.contains(loc);

  if (loc.startsWith('${AppRoutes.joinPrefix}/')) return null;

  if (auth.inPasswordRecovery) {
    return loc == AppRoutes.resetPassword ? null : AppRoutes.resetPassword;
  }
  if (!auth.isSignedIn) {
    return isPublic ? null : AppRoutes.login;
  }
  if (isPublic || loc == AppRoutes.resetPassword) {
    final invite = SessionPrefs.pendingInvite;
    return invite != null ? AppRoutes.joinGroup(invite) : AppRoutes.home;
  }
  // Returning from an OAuth sign-in lands on home: resume a pending invite.
  if (loc == AppRoutes.home && SessionPrefs.pendingInvite != null) {
    return AppRoutes.joinGroup(SessionPrefs.pendingInvite!);
  }
  return null;
}

final GoRouter appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: AppRoutes.home,
  refreshListenable: AuthController.instance,
  redirect: _guard,
  routes: [
    // Auth
    _page(AppRoutes.login, (_) => const LoginPage()),
    _page(AppRoutes.register, (_) => const RegisterPage()),
    _page(AppRoutes.forgotPassword, (_) => const ForgotPasswordPage()),
    _page(AppRoutes.resetPassword, (_) => const ResetPasswordPage()),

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
    _page(AppRoutes.addTransfer, (_) => const AddTransferPage()),
    _page(AppRoutes.accounts, (_) => const AccountsPage()),
    _page(AppRoutes.budgets, (_) => const BudgetsPage()),
    _page(AppRoutes.debts, (_) => const DebtsPage()),
    _page(AppRoutes.savingsGoals, (_) => const SavingsGoalsPage()),
    _page(AppRoutes.notifications, (_) => const NotificationsPage()),
    _page(AppRoutes.profile, (_) => const ProfilePage()),
    _page(AppRoutes.editProfile, (_) => const EditProfilePage()),
    _page(AppRoutes.settings, (_) => const SettingsPage()),
    _page(AppRoutes.recurring, (_) => const RecurringPage()),
    _page(AppRoutes.portfolio, (_) => const PortfolioPage()),
    _page(AppRoutes.subscriptions, (_) => const SubscriptionsPage()),
    _page(AppRoutes.calendar, (_) => const CalendarPage()),
    _page(AppRoutes.assistant, (_) => const AssistantPage()),
    _page(AppRoutes.currencies, (_) => const CurrenciesPage()),
    _page(AppRoutes.changePassword, (_) => const ChangePasswordPage()),
    _page(AppRoutes.join, (s) => JoinGroupPage(token: s.pathParameters['token'] ?? '')),
  ],
);
