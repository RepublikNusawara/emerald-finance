/// Single source of truth for which roadmap stage delivers a feature.
/// Values are stage numbers ('' = scheduled for a later stage, shown as
/// "Coming soon"); StageBadge renders them as "Stage 03" /
/// "Tahap 03". Used so the UI never pretends a feature works.
abstract final class FeatureStage {
  static const String auth = '02';
  static const String accounts = '03';
  static const String transactions = '03';
  static const String budgets = '09';
  static const String savingsGoals = '11';
  static const String debts = '08';
  static const String groups = '06';
  static const String reports = '10';
  static const String notifications = '';
  static const String preferences = '';
}
