/// Single source of truth for which roadmap stage delivers a feature.
/// Used by placeholder badges so the UI never pretends a feature works.
abstract final class FeatureStage {
  static const String auth = 'Stage 02';
  static const String accounts = 'Stage 03';
  static const String transactions = 'Stage 03';
  static const String budgets = 'Stage 04';
  static const String savingsGoals = 'Stage 04';
  static const String debts = 'Stage 04';
  static const String groups = 'Stage 05';
  static const String reports = 'Stage 06';
  static const String notifications = 'Stage 06';
  static const String preferences = 'Stage 06';
}
