/// All route paths in one place — never hard-code paths in widgets.
abstract final class AppRoutes {
  // Shell tabs
  static const String home = '/home';
  static const String activity = '/activity';
  static const String groups = '/groups';
  static const String reports = '/reports';

  // Full-screen pages
  static const String addIncome = '/add-income';
  static const String addExpense = '/add-expense';
  static const String accounts = '/accounts';
  static const String budgets = '/budgets';
  static const String debts = '/debts';
  static const String savingsGoals = '/savings-goals';
  static const String notifications = '/notifications';
  static const String profile = '/profile';
  static const String settings = '/settings';

  /// Nested under [groups]: /groups/:groupId
  static const String groupDetailsSegment = ':groupId';
  static String groupDetails(String groupId) => '$groups/$groupId';
}
