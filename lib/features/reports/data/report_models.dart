/// Financial report read model, built entirely by the `financial_report` RPC.
library;

double _n(Object? v) => v == null ? 0 : (v is num ? v.toDouble() : double.parse('$v'));
double? _nn(Object? v) => v == null ? null : _n(v);
DateTime _day(Object? v) {
  final d = DateTime.parse('$v');
  return DateTime(d.year, d.month, d.day);
}

enum ReportKind { daily, weekly, monthly, annual, custom }

class ReportCategory {
  const ReportCategory({this.categoryId, this.slug, this.name, this.icon, this.colorSlot, required this.total, required this.count});

  factory ReportCategory.fromJson(Map<String, dynamic> j) => ReportCategory(
        categoryId: j['category_id'] as String?,
        slug: j['slug'] as String?,
        name: j['name'] as String?,
        icon: j['icon'] as String?,
        colorSlot: (j['color_slot'] as num?)?.toInt(),
        total: _n(j['total']),
        count: (j['n'] as num?)?.toInt() ?? 0,
      );

  final String? categoryId;
  final String? slug;
  final String? name;
  final String? icon;
  final int? colorSlot;
  final double total;
  final int count;
}

class ReportBucket {
  const ReportBucket({required this.start, required this.end, required this.income, required this.expense, required this.net, required this.cumulative});

  factory ReportBucket.fromJson(Map<String, dynamic> j) => ReportBucket(
        start: _day(j['start']),
        end: _day(j['end']),
        income: _n(j['income']),
        expense: _n(j['expense']),
        net: _n(j['net']),
        cumulative: _n(j['cumulative']),
      );

  final DateTime start;
  final DateTime end;
  final double income;
  final double expense;
  final double net;
  final double cumulative;
}

class MonthFlow {
  const MonthFlow(this.month, this.income, this.expense, this.net);
  final DateTime month;
  final double income;
  final double expense;
  final double net;
}

class CategoryTrend {
  const CategoryTrend({this.slug, this.name, this.colorSlot, required this.months});
  final String? slug;
  final String? name;
  final int? colorSlot;
  final List<(DateTime, double)> months;
}

class Compare {
  const Compare({required this.income, required this.expense, required this.prevIncome, required this.prevExpense});
  final double income;
  final double expense;
  final double prevIncome;
  final double prevExpense;
  double get net => income - expense;
  double get prevNet => prevIncome - prevExpense;
}

class ReportAccount {
  const ReportAccount(this.name, this.type, this.balance);
  final String name;
  final String type;
  final double balance;
}

class ReportBudget {
  const ReportBudget({required this.title, required this.amount, required this.spent, this.pct});
  final String title;
  final double amount;
  final double spent;
  final double? pct;
}

class FinancialReport {
  const FinancialReport({
    required this.currency,
    required this.from,
    required this.to,
    required this.bucket,
    required this.generatedAt,
    required this.income,
    required this.expense,
    required this.net,
    this.savingsRate,
    required this.transactionCount,
    required this.transferCount,
    required this.avgDailyExpense,
    required this.expenseByCategory,
    required this.incomeByCategory,
    required this.series,
    required this.monthlyTrend,
    required this.categoryTrends,
    required this.previousPeriod,
    required this.monthCompare,
    required this.yearCompare,
    required this.year,
    required this.accounts,
    required this.netWorthAccounts,
    required this.netWorthOwedToMe,
    required this.netWorthIOwe,
    required this.netWorth,
    required this.budgets,
  });

  factory FinancialReport.fromJson(Map<String, dynamic> j) {
    final s = j['summary'] as Map<String, dynamic>;
    final c = j['comparisons'] as Map<String, dynamic>;
    final pp = c['previous_period'] as Map<String, dynamic>;
    final mc = c['month'] as Map<String, dynamic>;
    final yc = c['year'] as Map<String, dynamic>;
    final nw = j['net_worth'] as Map<String, dynamic>;
    List<Map<String, dynamic>> list(String k) => [for (final e in (j[k] as List? ?? const [])) e as Map<String, dynamic>];
    return FinancialReport(
      currency: j['currency'] as String,
      from: _day(j['from']),
      to: _day(j['to']),
      bucket: j['bucket'] as String,
      generatedAt: DateTime.parse('${j['generated_at']}').toLocal(),
      income: _n(s['income']),
      expense: _n(s['expense']),
      net: _n(s['net']),
      savingsRate: _nn(s['savings_rate']),
      transactionCount: (s['transactions'] as num?)?.toInt() ?? 0,
      transferCount: (s['transfers'] as num?)?.toInt() ?? 0,
      avgDailyExpense: _n(s['avg_daily_expense']),
      expenseByCategory: [for (final e in list('expense_by_category')) ReportCategory.fromJson(e)],
      incomeByCategory: [for (final e in list('income_by_category')) ReportCategory.fromJson(e)],
      series: [for (final e in list('series')) ReportBucket.fromJson(e)],
      monthlyTrend: [
        for (final e in list('monthly_trend'))
          MonthFlow(_day(e['month']), _n(e['income']), _n(e['expense']), _n(e['net'])),
      ],
      categoryTrends: [
        for (final e in list('category_trends'))
          CategoryTrend(
            slug: e['slug'] as String?,
            name: e['name'] as String?,
            colorSlot: (e['color_slot'] as num?)?.toInt(),
            months: [for (final m in (e['months'] as List)) (_day(m['month']), _n(m['total']))],
          ),
      ],
      previousPeriod: Compare(
        income: _n(s['income']),
        expense: _n(s['expense']),
        prevIncome: _n(pp['income']),
        prevExpense: _n(pp['expense']),
      ),
      monthCompare: Compare(
        income: _n(mc['income']),
        expense: _n(mc['expense']),
        prevIncome: _n(mc['prev_income']),
        prevExpense: _n(mc['prev_expense']),
      ),
      yearCompare: Compare(
        income: _n(yc['income']),
        expense: _n(yc['expense']),
        prevIncome: _n(yc['prev_income']),
        prevExpense: _n(yc['prev_expense']),
      ),
      year: (yc['year'] as num?)?.toInt() ?? DateTime.now().year,
      accounts: [
        for (final a in list('accounts')) ReportAccount(a['name'] as String, a['type'] as String, _n(a['balance'])),
      ],
      netWorthAccounts: _n(nw['accounts']),
      netWorthOwedToMe: _n(nw['owed_to_me']),
      netWorthIOwe: _n(nw['i_owe']),
      netWorth: _n(nw['total']),
      budgets: [
        for (final b in list('budgets'))
          ReportBudget(
            title: (b['name'] as String?) ?? (b['category_name'] as String?) ?? '',
            amount: _n(b['amount']),
            spent: _n(b['spent']),
            pct: _nn(b['pct']),
          ),
      ],
    );
  }

  final String currency;
  final DateTime from;
  final DateTime to;
  final String bucket;
  final DateTime generatedAt;
  final double income;
  final double expense;
  final double net;
  final double? savingsRate;
  final int transactionCount;
  final int transferCount;
  final double avgDailyExpense;
  final List<ReportCategory> expenseByCategory;
  final List<ReportCategory> incomeByCategory;
  final List<ReportBucket> series;
  final List<MonthFlow> monthlyTrend;
  final List<CategoryTrend> categoryTrends;
  final Compare previousPeriod;
  final Compare monthCompare;
  final Compare yearCompare;
  final int year;
  final List<ReportAccount> accounts;
  final double netWorthAccounts;
  final double netWorthOwedToMe;
  final double netWorthIOwe;
  final double netWorth;
  final List<ReportBudget> budgets;
}
