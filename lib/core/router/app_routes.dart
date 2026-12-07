/// All route paths in one place — never hard-code paths in widgets.
abstract final class AppRoutes {
  // Auth (public)
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String resetPassword = '/reset-password';

  static const Set<String> publicRoutes = {
    login,
    register,
    forgotPassword,
  };

  // Shell tabs
  static const String home = '/home';
  static const String activity = '/activity';
  static const String groups = '/groups';
  static const String reports = '/reports';

  // Full-screen pages
  static const String addIncome = '/add-income';
  static const String addExpense = '/add-expense';
  static const String addTransfer = '/add-transfer';
  static const String accounts = '/accounts';
  static const String budgets = '/budgets';
  static const String debts = '/debts';
  static const String savingsGoals = '/savings-goals';
  static const String portfolio = '/portfolio';
  static const String notifications = '/notifications';
  static const String profile = '/profile';
  static const String editProfile = '/profile/edit';
  static const String settings = '/settings';
  static const String recurring = '/recurring';
  static const String subscriptions = '/subscriptions';
  static const String calendar = '/calendar';
  static const String assistant = '/assistant';
  static const String currencies = '/currencies';
  static const String changePassword = '/settings/change-password';

  /// Nested under [groups]: /groups/:groupId
  static const String groupDetailsSegment = ':groupId';
  static String groupDetails(String groupId) => '$groups/$groupId';

  /// Invitation landing page — reachable signed in or out.
  static const String joinPrefix = '/join';
  static const String join = '$joinPrefix/:token';
  static String joinGroup(String token) => '$joinPrefix/$token';
}
