/// Personal debts (I owe / owed to me) read from the `debt_balances` view,
/// where outstanding amounts and status are calculated by the database.
library;

double _n(Object? v) => v == null ? 0 : (v is num ? v.toDouble() : double.parse('$v'));
DateTime? _day(Object? v) {
  if (v == null) return null;
  final d = DateTime.parse('$v');
  return DateTime(d.year, d.month, d.day);
}

enum DebtDirection {
  owedToMe,
  iOwe;

  String get db => this == DebtDirection.owedToMe ? 'owed_to_me' : 'i_owe';
  static DebtDirection parse(String? v) => v == 'i_owe' ? DebtDirection.iOwe : DebtDirection.owedToMe;
}

enum DebtStatus {
  pending,
  partial,
  paid,
  overdue;

  static DebtStatus parse(String? v) =>
      DebtStatus.values.firstWhere((s) => s.name == v, orElse: () => DebtStatus.pending);
}

class Debt {
  const Debt({
    required this.id,
    required this.direction,
    required this.person,
    this.contact,
    required this.amount,
    required this.currency,
    required this.borrowedOn,
    this.dueDate,
    this.description,
    this.notes,
    this.attachmentPath,
    this.accountId,
    this.remindDaysBefore,
    required this.paid,
    required this.outstanding,
    required this.paymentCount,
    this.lastPaidOn,
    required this.status,
    required this.reminderDue,
  });

  factory Debt.fromJson(Map<String, dynamic> j) => Debt(
        id: j['id'] as String,
        direction: DebtDirection.parse(j['direction'] as String?),
        person: j['counterparty'] as String,
        contact: j['contact'] as String?,
        amount: _n(j['amount']),
        currency: j['currency'] as String,
        borrowedOn: _day(j['borrowed_on']) ?? DateTime.now(),
        dueDate: _day(j['due_date']),
        description: j['description'] as String?,
        notes: j['note'] as String?,
        attachmentPath: j['attachment_path'] as String?,
        accountId: j['account_id'] as String?,
        remindDaysBefore: (j['remind_days_before'] as num?)?.toInt(),
        paid: _n(j['paid']),
        outstanding: _n(j['outstanding']),
        paymentCount: (j['payment_count'] as num?)?.toInt() ?? 0,
        lastPaidOn: _day(j['last_paid_on']),
        status: DebtStatus.parse(j['status'] as String?),
        reminderDue: j['reminder_due'] == true,
      );

  final String id;
  final DebtDirection direction;
  final String person;
  final String? contact;
  final double amount;
  final String currency;
  final DateTime borrowedOn;
  final DateTime? dueDate;
  final String? description;
  final String? notes;
  final String? attachmentPath;
  final String? accountId;
  final int? remindDaysBefore;
  final double paid;
  final double outstanding;
  final int paymentCount;
  final DateTime? lastPaidOn;
  final DebtStatus status;
  final bool reminderDue;

  bool get isOpen => outstanding > 0;
  double get progress => amount <= 0 ? 0 : (paid / amount).clamp(0, 1).toDouble();

  /// Days until due (negative when overdue); null without a due date.
  int? get daysLeft {
    if (dueDate == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return dueDate!.difference(today).inDays;
  }
}

class DebtPayment {
  const DebtPayment({
    required this.id,
    required this.debtId,
    required this.amount,
    required this.paidOn,
    this.accountId,
    this.note,
  });

  factory DebtPayment.fromJson(Map<String, dynamic> j) => DebtPayment(
        id: j['id'] as String,
        debtId: j['debt_id'] as String,
        amount: _n(j['amount']),
        paidOn: _day(j['paid_on']) ?? DateTime.now(),
        accountId: j['account_id'] as String?,
        note: j['note'] as String?,
      );

  final String id;
  final String debtId;
  final double amount;
  final DateTime paidOn;
  final String? accountId;
  final String? note;
}

class DebtTotals {
  const DebtTotals({
    required this.currency,
    required this.owedToMe,
    required this.iOwe,
    required this.overdueOwedToMe,
    required this.overdueIOwe,
    required this.openCount,
  });

  factory DebtTotals.fromJson(Map<String, dynamic> j) => DebtTotals(
        currency: j['currency'] as String,
        owedToMe: _n(j['owed_to_me']),
        iOwe: _n(j['i_owe']),
        overdueOwedToMe: _n(j['overdue_owed_to_me']),
        overdueIOwe: _n(j['overdue_i_owe']),
        openCount: (j['open_count'] as num?)?.toInt() ?? 0,
      );

  final String currency;
  final double owedToMe;
  final double iOwe;
  final double overdueOwedToMe;
  final double overdueIOwe;
  final int openCount;
}

class DebtsOverview {
  const DebtsOverview({
    required this.totals,
    required this.openCount,
    required this.overdueCount,
    required this.reminderCount,
  });

  factory DebtsOverview.fromJson(Map<String, dynamic> j) => DebtsOverview(
        totals: [for (final t in (j['totals'] as List)) DebtTotals.fromJson(t as Map<String, dynamic>)],
        openCount: (j['open_count'] as num?)?.toInt() ?? 0,
        overdueCount: (j['overdue_count'] as num?)?.toInt() ?? 0,
        reminderCount: (j['reminder_count'] as num?)?.toInt() ?? 0,
      );

  final List<DebtTotals> totals;
  final int openCount;
  final int overdueCount;
  final int reminderCount;
}

/// Money a debt moved in one account (signed from the account's view).
class DebtMovement {
  const DebtMovement({
    required this.debtId,
    required this.person,
    required this.kind,
    required this.amount,
    required this.currency,
    required this.date,
  });

  factory DebtMovement.fromJson(Map<String, dynamic> j) => DebtMovement(
        debtId: j['debt_id'] as String,
        person: j['counterparty'] as String,
        kind: j['kind'] as String,
        amount: _n(j['amount']),
        currency: j['currency'] as String,
        date: _day(j['occurred_on']) ?? DateTime.now(),
      );

  final String debtId;
  final String person;

  /// lent | borrowed | repaid_to_me | i_repaid
  final String kind;
  final double amount;
  final String currency;
  final DateTime date;
}

/// Normalised person key: one "account" per person and direction.
String debtPersonKey(String name) => name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// All debts with one person in one direction, shown as a single account.
class DebtPerson {
  DebtPerson({required this.name, required this.direction, required this.debts});

  final String name;
  final DebtDirection direction;

  /// Newest first.
  final List<Debt> debts;

  String get key => debtPersonKey(name);
  bool get isOpen => debts.any((d) => d.isOpen);
  int get openCount => debts.where((d) => d.isOpen).length;
  bool get hasOverdue => debts.any((d) => d.status == DebtStatus.overdue);
  DateTime get latest => debts.first.borrowedOn;

  Map<String, double> _sum(double Function(Debt d) f) {
    final m = <String, double>{};
    for (final d in debts) {
      m[d.currency] = (m[d.currency] ?? 0) + f(d);
    }
    return m;
  }

  /// Outstanding per currency (never converted).
  Map<String, double> get outstanding => _sum((d) => d.outstanding);
  Map<String, double> get total => _sum((d) => d.amount);
  Map<String, double> get paid => _sum((d) => d.paid);

  /// Groups debts into person accounts (direction + name, case-insensitive).
  static List<DebtPerson> group(Iterable<Debt> debts) {
    final map = <String, DebtPerson>{};
    for (final d in debts) {
      final k = '${d.direction.db}|${debtPersonKey(d.person)}';
      map.putIfAbsent(k, () => DebtPerson(name: d.person.trim(), direction: d.direction, debts: [])).debts.add(d);
    }
    final list = map.values.toList();
    for (final p in list) {
      p.debts.sort((a, b) => b.borrowedOn.compareTo(a.borrowedOn));
    }
    list.sort((a, b) => b.latest.compareTo(a.latest));
    return list;
  }
}
