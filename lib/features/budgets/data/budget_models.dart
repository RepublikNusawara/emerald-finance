/// Budgets with server-computed periods, spending and alert levels.
library;

double _n(Object? v) => v == null ? 0 : (v is num ? v.toDouble() : double.parse('$v'));
double? _nn(Object? v) => v == null ? null : _n(v);
DateTime? _day(Object? v) {
  if (v == null) return null;
  final d = DateTime.parse('$v');
  return DateTime(d.year, d.month, d.day);
}

enum BudgetRecurrence {
  none,
  weekly,
  monthly,
  yearly;

  static BudgetRecurrence parse(String? v) =>
      BudgetRecurrence.values.firstWhere((r) => r.name == v, orElse: () => BudgetRecurrence.monthly);
}

/// 80%, 90%, reached 100%, or over the limit.
enum BudgetAlert {
  p80,
  p90,
  reached,
  exceeded;

  static BudgetAlert? parse(String? v) {
    for (final a in BudgetAlert.values) {
      if (a.name == v) return a;
    }
    return null;
  }
}

enum BudgetState { active, upcoming, ended }

class Budget {
  const Budget({
    required this.id,
    this.name,
    this.categoryId,
    this.categorySlug,
    this.categoryName,
    this.categoryIcon,
    this.categoryColor,
    required this.amount,
    required this.currency,
    required this.startDate,
    this.endDate,
    required this.recurrence,
    required this.state,
    this.periodStart,
    this.periodEnd,
    this.spent,
    required this.remaining,
    this.pct,
    this.alert,
    this.prevStart,
    this.prevEnd,
    this.prevSpent,
  });

  factory Budget.fromJson(Map<String, dynamic> j) => Budget(
        id: j['id'] as String,
        name: j['name'] as String?,
        categoryId: j['category_id'] as String?,
        categorySlug: j['category_slug'] as String?,
        categoryName: j['category_name'] as String?,
        categoryIcon: j['category_icon'] as String?,
        categoryColor: (j['category_color'] as num?)?.toInt(),
        amount: _n(j['amount']),
        currency: j['currency'] as String,
        startDate: _day(j['start_date'])!,
        endDate: _day(j['end_date']),
        recurrence: BudgetRecurrence.parse(j['recurrence'] as String?),
        state: switch (j['state']) {
          'upcoming' => BudgetState.upcoming,
          'ended' => BudgetState.ended,
          _ => BudgetState.active,
        },
        periodStart: _day(j['period_start']),
        periodEnd: _day(j['period_end']),
        spent: _nn(j['spent']),
        remaining: _n(j['remaining']),
        pct: _nn(j['pct']),
        alert: BudgetAlert.parse(j['alert'] as String?),
        prevStart: _day(j['prev_start']),
        prevEnd: _day(j['prev_end']),
        prevSpent: _nn(j['prev_spent']),
      );

  final String id;
  final String? name;

  /// Null = all personal expenses in this currency.
  final String? categoryId;
  final String? categorySlug;
  final String? categoryName;
  final String? categoryIcon;
  final int? categoryColor;
  final double amount;
  final String currency;
  final DateTime startDate;
  final DateTime? endDate;
  final BudgetRecurrence recurrence;
  final BudgetState state;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final double? spent;
  final double remaining;
  final double? pct;
  final BudgetAlert? alert;
  final DateTime? prevStart;
  final DateTime? prevEnd;
  final double? prevSpent;

  bool get isActive => state == BudgetState.active;
  double get progress => amount <= 0 ? 0 : ((spent ?? 0) / amount).clamp(0, 1).toDouble();

  int? get daysLeft {
    if (periodEnd == null) return null;
    final now = DateTime.now();
    return periodEnd!.difference(DateTime(now.year, now.month, now.day)).inDays;
  }
}

class BudgetTotals {
  const BudgetTotals({
    required this.currency,
    required this.allocated,
    required this.spent,
    required this.remaining,
    required this.pct,
    required this.count,
  });

  factory BudgetTotals.fromJson(Map<String, dynamic> j) => BudgetTotals(
        currency: j['currency'] as String,
        allocated: _n(j['allocated']),
        spent: _n(j['spent']),
        remaining: _n(j['remaining']),
        pct: _n(j['pct']),
        count: (j['count'] as num?)?.toInt() ?? 0,
      );

  final String currency;
  final double allocated;

  /// Eligible personal spending, each expense counted once.
  final double spent;
  final double remaining;
  final double pct;
  final int count;
}

class BudgetsOverview {
  const BudgetsOverview({required this.budgets, required this.totals});

  factory BudgetsOverview.fromJson(Map<String, dynamic> j) => BudgetsOverview(
        budgets: [for (final b in (j['budgets'] as List)) Budget.fromJson(b as Map<String, dynamic>)],
        totals: [for (final t in (j['totals'] as List)) BudgetTotals.fromJson(t as Map<String, dynamic>)],
      );

  final List<Budget> budgets;
  final List<BudgetTotals> totals;

  List<Budget> get alerts => [for (final b in budgets) if (b.alert != null) b];
}

class CategoryCompare {
  const CategoryCompare({
    this.categoryId,
    this.slug,
    this.name,
    this.icon,
    this.colorSlot,
    required this.thisMonth,
    required this.lastMonth,
  });

  factory CategoryCompare.fromJson(Map<String, dynamic> j) => CategoryCompare(
        categoryId: j['category_id'] as String?,
        slug: j['slug'] as String?,
        name: j['name'] as String?,
        icon: j['icon'] as String?,
        colorSlot: (j['color_slot'] as num?)?.toInt(),
        thisMonth: _n(j['this_month']),
        lastMonth: _n(j['last_month']),
      );

  final String? categoryId;
  final String? slug;
  final String? name;
  final String? icon;
  final int? colorSlot;
  final double thisMonth;
  final double lastMonth;
}

class MonthBudget {
  const MonthBudget(this.month, this.spent, this.budget);
  final DateTime month;
  final double spent;
  final double? budget;
}

class BudgetAnalytics {
  const BudgetAnalytics({
    required this.currency,
    required this.thisMonth,
    required this.lastMonth,
    required this.categories,
    required this.months,
  });

  factory BudgetAnalytics.fromJson(Map<String, dynamic> j) => BudgetAnalytics(
        currency: j['currency'] as String,
        thisMonth: _n(j['this_month']),
        lastMonth: _n(j['last_month']),
        categories: [
          for (final c in (j['categories'] as List)) CategoryCompare.fromJson(c as Map<String, dynamic>)
        ],
        months: [
          for (final m in (j['months'] as List? ?? const []))
            MonthBudget(_day(m['month'])!, _n(m['spent']), _nn(m['budget'])),
        ],
      );

  final String currency;
  final double thisMonth;
  final double lastMonth;
  final List<CategoryCompare> categories;
  final List<MonthBudget> months;
}
