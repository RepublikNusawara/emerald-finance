/// Single source of truth for which roadmap stage delivers a feature.
/// Values are stage numbers; StageBadge renders them as "Stage 03" /
/// "Tahap 03". Used so the UI never pretends a feature works.
abstract final class FeatureStage {
  static const String auth = '02';
  static const String accounts = '03';
  static const String transactions = '03';
  static const String budgets = '04';
  static const String savingsGoals = '04';
  static const String debts = '04';
  static const String groups = '05';
  static const String reports = '06';
  static const String notifications = '06';
  static const String preferences = '06';
}
