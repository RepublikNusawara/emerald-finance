import 'package:flutter/foundation.dart';

double _num(Object? v) => v == null ? 0 : (v as num).toDouble();
double? _numOrNull(Object? v) => v == null ? null : (v as num).toDouble();
DateTime _date(Object? v) => DateTime.parse('$v');

enum AccountType { cash, bank, ewallet, creditCard, savings, investment, other }

extension AccountTypeX on AccountType {
  String get db => switch (this) {
        AccountType.creditCard => 'credit_card',
        _ => name,
      };

  static AccountType parse(String? v) => switch (v) {
        'cash' => AccountType.cash,
        'ewallet' => AccountType.ewallet,
        'credit_card' => AccountType.creditCard,
        'savings' => AccountType.savings,
        'investment' => AccountType.investment,
        'other' => AccountType.other,
        _ => AccountType.bank,
      };
}

@immutable
class Account {
  const Account({
    required this.id,
    required this.name,
    required this.type,
    required this.currency,
    required this.openingBalance,
    required this.isArchived,
    this.balance = 0,
  });

  final String id;
  final String name;
  final AccountType type;
  final String currency;
  final double openingBalance;
  final bool isArchived;

  /// Current balance (opening + income − expense ± transfers).
  final double balance;

  factory Account.fromJson(Map<String, dynamic> j, {double? balance}) =>
      Account(
        id: j['id'] as String,
        name: j['name'] as String,
        type: AccountTypeX.parse(j['type'] as String?),
        currency: j['currency'] as String,
        openingBalance: _num(j['opening_balance']),
        isArchived: j['is_archived'] == true,
        balance: balance ?? _num(j['opening_balance']),
      );
}

enum TxnType { income, expense, transfer }

TxnType parseTxnType(String v) => switch (v) {
      'income' => TxnType.income,
      'transfer' => TxnType.transfer,
      _ => TxnType.expense,
    };

@immutable
class TxnCategory {
  const TxnCategory({
    required this.id,
    required this.kind,
    required this.name,
    required this.icon,
    this.slug,
    this.colorSlot,
    this.isCustom = false,
  });

  final String id;
  final TxnType kind;
  final String? slug;
  final String name;
  final String icon;
  final int? colorSlot;
  final bool isCustom;

  factory TxnCategory.fromJson(Map<String, dynamic> j) => TxnCategory(
        id: j['id'] as String,
        kind: parseTxnType(j['kind'] as String),
        slug: j['slug'] as String?,
        name: j['name'] as String,
        icon: (j['icon'] as String?) ?? 'category',
        colorSlot: (j['color_slot'] as num?)?.toInt(),
        isCustom: j['user_id'] != null,
      );
}

/// Lightweight account reference embedded in a transaction.
@immutable
class AccountRef {
  const AccountRef(this.id, this.name, this.currency);
  final String id;
  final String name;
  final String currency;

  static AccountRef? fromJson(Object? j) {
    if (j is! Map) return null;
    return AccountRef(
        j['id'] as String, j['name'] as String, j['currency'] as String);
  }
}

@immutable
class Txn {
  const Txn({
    required this.id,
    required this.type,
    required this.amount,
    required this.currency,
    required this.date,
    required this.account,
    this.category,
    this.description,
    this.toAccount,
    this.transferAmount,
  });

  final String id;
  final TxnType type;
  final double amount;
  final String currency;
  final DateTime date;
  final AccountRef? account;
  final TxnCategory? category;
  final String? description;
  final AccountRef? toAccount;
  final double? transferAmount;

  factory Txn.fromJson(Map<String, dynamic> j) => Txn(
        id: j['id'] as String,
        type: parseTxnType(j['type'] as String),
        amount: _num(j['amount']),
        currency: j['currency'] as String,
        date: _date(j['occurred_on']),
        account: AccountRef.fromJson(j['account']),
        category: j['category'] is Map
            ? TxnCategory.fromJson(Map<String, dynamic>.from(j['category'] as Map))
            : null,
        description: j['description'] as String?,
        toAccount: AccountRef.fromJson(j['to_account']),
        transferAmount: _numOrNull(j['transfer_amount']),
      );
}

// ------------------------------------------------------------- Dashboard DTOs

@immutable
class CurrencyAmount {
  const CurrencyAmount(this.currency, this.amount);
  final String currency;
  final double amount;
}

@immutable
class CategorySpend {
  const CategorySpend({
    required this.total,
    this.categoryId,
    this.slug,
    this.name,
    this.icon,
    this.colorSlot,
  });
  final String? categoryId;
  final String? slug;
  final String? name;
  final String? icon;
  final int? colorSlot;
  final double total;
}

@immutable
class MonthPoint {
  const MonthPoint(this.month, this.income, this.expense);
  final DateTime month;
  final double income;
  final double expense;
  double get net => income - expense;
}

@immutable
class DayPoint {
  const DayPoint(this.day, this.expense);
  final DateTime day;
  final double expense;
}

@immutable
class UpcomingItem {
  const UpcomingItem({
    required this.kind,
    required this.title,
    required this.amount,
    required this.currency,
    required this.dueDate,
    this.direction,
    this.frequency,
  });
  final String kind; // bill | debt
  final String title;
  final double amount;
  final String currency;
  final DateTime dueDate;
  final String? direction; // owed_to_me | i_owe
  final String? frequency;
}

@immutable
class DashboardData {
  const DashboardData({
    required this.currency,
    required this.hasAccounts,
    required this.hasTransactions,
    required this.balances,
    required this.balance,
    required this.income,
    required this.expense,
    required this.owedToMe,
    required this.iOwe,
    required this.budgetLimit,
    required this.budgetSpent,
    required this.byCategory,
    required this.incomeVsExpense,
    required this.weekly,
    required this.trend,
    required this.upcoming,
  });

  final String currency;
  final bool hasAccounts;
  final bool hasTransactions;
  final List<CurrencyAmount> balances;
  final double balance;
  final double income;
  final double expense;
  final double owedToMe;
  final double iOwe;
  final double? budgetLimit;
  final double budgetSpent;
  final List<CategorySpend> byCategory;
  final List<MonthPoint> incomeVsExpense;
  final List<DayPoint> weekly;
  final List<MonthPoint> trend;
  final List<UpcomingItem> upcoming;

  double? get budgetRemaining =>
      budgetLimit == null ? null : budgetLimit! - budgetSpent;

  factory DashboardData.fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> list(String k) => [
          for (final e in (j[k] as List? ?? const []))
            Map<String, dynamic>.from(e as Map),
        ];
    final s = Map<String, dynamic>.from(j['summary'] as Map);
    MonthPoint month(Map<String, dynamic> m) =>
        MonthPoint(_date(m['month']), _num(m['income']), _num(m['expense']));
    return DashboardData(
      currency: j['currency'] as String,
      hasAccounts: j['has_accounts'] == true,
      hasTransactions: j['has_transactions'] == true,
      balances: [
        for (final b in list('balances'))
          CurrencyAmount(b['currency'] as String, _num(b['balance'])),
      ],
      balance: _num(s['balance']),
      income: _num(s['income']),
      expense: _num(s['expense']),
      owedToMe: _num(s['owed_to_me']),
      iOwe: _num(s['i_owe']),
      budgetLimit: _numOrNull(s['budget_limit']),
      budgetSpent: _num(s['budget_spent']),
      byCategory: [
        for (final c in list('by_category'))
          CategorySpend(
            categoryId: c['category_id'] as String?,
            slug: c['slug'] as String?,
            name: c['name'] as String?,
            icon: c['icon'] as String?,
            colorSlot: (c['color_slot'] as num?)?.toInt(),
            total: _num(c['total']),
          ),
      ],
      incomeVsExpense: [for (final m in list('income_vs_expense')) month(m)],
      weekly: [
        for (final d in list('weekly'))
          DayPoint(_date(d['day']), _num(d['expense'])),
      ],
      trend: [for (final m in list('trend')) month(m)],
      upcoming: [
        for (final u in list('upcoming'))
          UpcomingItem(
            kind: u['kind'] as String,
            title: u['title'] as String,
            amount: _num(u['amount']),
            currency: u['currency'] as String,
            dueDate: _date(u['due_date']),
            direction: u['direction'] as String?,
            frequency: u['frequency'] as String?,
          ),
      ],
    );
  }
}
