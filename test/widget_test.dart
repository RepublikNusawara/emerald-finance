import 'package:emerald_finance/core/config/env.dart';
import 'package:emerald_finance/core/constants/locale_data.dart';
import 'package:emerald_finance/core/finance/money.dart';
import 'package:emerald_finance/features/home/dashboard_filter.dart';
import 'package:emerald_finance/core/i18n/strings.dart';
import 'package:emerald_finance/features/assistant/data/ai_repository.dart';
import 'package:emerald_finance/features/budgets/data/budget_models.dart';
import 'package:emerald_finance/features/finance/data/models.dart';
import 'package:emerald_finance/features/reports/data/report_models.dart';
import 'package:emerald_finance/features/reports/report_export.dart';
import 'package:emerald_finance/features/debts/data/debt_models.dart';
import 'package:emerald_finance/features/groups/data/group_models.dart';
import 'package:emerald_finance/features/groups/data/group_repository.dart';
import 'package:emerald_finance/features/groups/ui/group_expense_form.dart';
import 'package:emerald_finance/core/i18n/strings.dart';
import 'package:emerald_finance/core/router/app_routes.dart';
import 'package:emerald_finance/core/utils/date_labels.dart';
import 'package:emerald_finance/features/profile/data/profile.dart';
import 'package:emerald_finance/shared/widgets/form_fields.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('greeting follows time of day', () {
    expect(DateLabels.greeting(DateTime(2026, 1, 1, 8)), 'Good morning');
    expect(DateLabels.greeting(DateTime(2026, 1, 1, 14)), 'Good afternoon');
    expect(DateLabels.greeting(DateTime(2026, 1, 1, 21)), 'Good evening');
    expect(DateLabels.greeting(DateTime(2026, 1, 1, 8), const SId()),
        'Selamat pagi');
    expect(DateLabels.short(DateTime(2026, 12, 2), const SId()), '2 Des 2026');
  });

  test('indonesian strings differ from english', () {
    const en = S();
    const id = SId();
    expect(id.navHome, isNot(en.navHome));
    expect(id.signIn, 'Masuk');
    expect(LocaleData.country('DE')?.localName('id'), 'Jerman');
    expect(LocaleData.currency('IDR')?.localName('id'), 'Rupiah Indonesia');
  });

  test('routes', () {
    expect(AppRoutes.groupDetails('abc'), '/groups/abc');
    expect(AppRoutes.publicRoutes.contains(AppRoutes.login), isTrue);
    expect(AppRoutes.publicRoutes.contains(AppRoutes.home), isFalse);
  });

  test('env empty without dart-define', () {
    expect(Env.hasSupabase, isFalse);
  });

  test('password rules', () {
    expect(Validators.newPassword('short1'), isNotNull);
    expect(Validators.newPassword('longpassword'), isNotNull);
    expect(Validators.newPassword('longpass123'), isNull);
    expect(Validators.email('a@b.co'), isNull);
    expect(Validators.email('nope'), isNotNull);
  });

  test('locale data', () {
    expect(LocaleData.country('ID')?.currency, 'IDR');
    expect(LocaleData.country('AU')?.flag, '🇦🇺');
    for (final c in LocaleData.countries) {
      expect(LocaleData.currency(c.currency), isNotNull, reason: c.code);
    }
  });

  test('profile parsing', () {
    final p = Profile.fromJson({
      'id': 'u1',
      'full_name': 'Julian Tan',
      'email': 'j@x.com',
      'currency': 'AUD',
      'notification_prefs': {'budget_alerts': true},
      'created_at': '2026-12-01T00:00:00Z',
    });
    expect(p.firstName, 'Julian');
    expect(p.initials, 'JT');
    expect(p.pref(NotificationPref.budgetAlerts), isTrue);
    expect(p.pref(NotificationPref.productUpdates), isFalse);
  });

  test('money parse & format (English separators)', () {
    expect(Money.parse('1,250.50', 'AUD'), 1250.5);
    expect(Money.parse('1.250', 'AUD'), 1250);
    expect(Money.parse('12.5', 'AUD'), 12.5);
    expect(Money.parse('1.250.000', 'IDR'), 1250000);
    expect(Money.parse('abc', 'IDR'), isNull);
    expect(Money.parse('0', 'IDR'), isNull);
    // Add/subtract expressions auto-sum.
    expect(Money.parse('100000+50000-20000', 'IDR'), 130000);
    expect(Money.parse('1.000 + 500', 'IDR'), 1500);
    expect(Money.parse('10.50 + 1.25', 'AUD'), 11.75);
    expect(Money.parse('100-100', 'IDR'), isNull); // zero not allowed
    expect(Money.parse('100-200', 'IDR'), isNull); // negative not allowed
    expect(Money.evaluate('100-250', 'IDR'), -150);
    // Multiply and divide (x / : accepted), with precedence.
    expect(Money.parse('50 x 3', 'IDR'), 150);
    expect(Money.parse('1.000 : 4', 'IDR'), 250);
    expect(Money.parse('100+50x2', 'IDR'), 200);
    expect(Money.parse('100000 x 1.5', 'AUD'), 150000);
    expect(Money.parse('100:0', 'IDR'), isNull); // divide by zero
    expect(Money.format(1250000, 'IDR'), 'Rp 1,250,000');
    expect(Money.format(1250.5, 'AUD'), r'A$1,250.50');
    expect(Money.format(-20, 'USD'), r'−$20.00');
    expect(Money.compact(1500000, 'IDR'), '1.5M');
  });

  test('dashboard ranges', () {
    final now = DateTime(2026, 12, 2); // Wednesday
    final w = DashboardRange.preset(RangePreset.thisWeek, now: now);
    expect(w.from, DateTime(2026, 11, 30));
    expect(w.to, DateTime(2026, 12, 6));
    final lm = DashboardRange.preset(RangePreset.lastMonth, now: now);
    expect(lm.from, DateTime(2026, 11, 1));
    expect(lm.to, DateTime(2026, 11, 30));
    final y = DashboardRange.preset(RangePreset.thisYear, now: now);
    expect(y.to, DateTime(2026, 12, 31));
  });

  test('group splits match the server (largest remainder)', () {
    final eq = GroupExpenseForm.splitMinor(100000, {'a': 1, 'b': 1, 'c': 1});
    expect(eq, {'a': 33334, 'b': 33333, 'c': 33333});
    final pct = GroupExpenseForm.splitMinor(99999, {'a': 50, 'b': 30, 'c': 20});
    expect(pct, {'a': 49999, 'b': 30000, 'c': 20000});
    final sh = GroupExpenseForm.splitMinor(30000, {'b': 1, 'c': 2});
    expect(sh, {'b': 10000, 'c': 20000});
    expect(GroupExpenseForm.splitMinor(1001, {'b': 1, 'c': 1}).values.reduce((a, b) => a + b), 1001);
  });

  test('invite tokens are read from links', () {
    const t = 'a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6';
    expect(GroupRepository.tokenFrom(GroupRepository.inviteLink(t)), t);
    expect(GroupRepository.tokenFrom(t), t);
    expect(GroupRepository.tokenFrom('hello'), isNull);
    expect(AppRoutes.joinGroup(t), '/join/$t');
  });

  test('settlement overview parses server balances, plan and payments', () {
    final o = GroupOverview.fromJson({
      'group': {'id': 'g', 'name': 'Trip', 'type': 'travel', 'currency': 'USD', 'my_role': 'member'},
      'me': 'you',
      'member_count': 4,
      'total_expenses': '1200.00',
      'expense_count': 4,
      'members': [
        {'user_id': 'alex', 'name': 'Alex', 'role': 'owner', 'paid': 400, 'share': 300, 'net': 100},
        {'user_id': 'you', 'name': 'You', 'role': 'member', 'paid': 200, 'share': 300, 'net': -100,
         'pending_out': 40},
      ],
      'suggestions': [
        {'from': 'you', 'to': 'alex', 'amount': 60},
      ],
      'my_owe': 60,
      'my_owed': 0,
      'payments': [
        {'id': 'p1', 'from_user': 'you', 'to_user': 'alex', 'amount': '40.00', 'currency': 'USD',
         'method': 'bank_transfer', 'status': 'pending', 'recorded_by': 'you',
         'created_at': '2026-12-02T01:00:00Z'},
      ],
      'recent': [],
      'invitations': [],
    });
    expect(o.myNet, -100);
    expect(o.suggestions.single.amount, 60);
    expect(o.myOwe, 60);
    expect(o.payments.single.method, PaymentMethod.bankTransfer);
    expect(o.myPendingSent.length, 1);
    expect(o.awaitingMyConfirmation, isEmpty);
    expect(PaymentMethod.eWallet.db, 'e_wallet');
  });

  test('debt records parse server balances and status', () {
    final d = Debt.fromJson({
      'id': 'd1',
      'direction': 'owed_to_me',
      'counterparty': 'Budi',
      'amount': 300000,
      'currency': 'IDR',
      'borrowed_on': '2026-11-20',
      'due_date': '2026-12-01',
      'paid': '100000.00',
      'outstanding': '200000.00',
      'payment_count': 1,
      'status': 'overdue',
      'reminder_due': true,
      'remind_days_before': 3,
    });
    expect(d.direction, DebtDirection.owedToMe);
    expect(d.outstanding, 200000);
    expect(d.progress, closeTo(1 / 3, 1e-9));
    expect(d.status, DebtStatus.overdue);
    expect(d.isOpen, isTrue);
    expect(DebtDirection.iOwe.db, 'i_owe');
  });

  test('debts group into one account per person and direction', () {
    Debt mk(String id, String dir, String who, num amt, num out, String on) => Debt.fromJson({
          'id': id, 'direction': dir, 'counterparty': who, 'amount': amt, 'currency': 'IDR',
          'borrowed_on': on, 'paid': amt - out, 'outstanding': out, 'status': out > 0 ? 'pending' : 'paid',
        });
    final people = DebtPerson.group([
      mk('a', 'owed_to_me', 'Budi', 100, 100, '2026-11-01'),
      mk('b', 'owed_to_me', ' budi ', 50, 20, '2026-12-01'),
      mk('c', 'i_owe', 'Budi', 30, 30, '2026-10-01'),
    ]);
    expect(people.length, 2);
    final budi = people.firstWhere((x) => x.direction == DebtDirection.owedToMe);
    expect(budi.debts.length, 2);
    expect(budi.debts.first.id, 'b');
    expect(budi.outstanding['IDR'], 120);
    expect(budi.openCount, 2);
  });

  test('budget overview parses periods, alerts and totals', () {
    final o = BudgetsOverview.fromJson({
      'budgets': [
        {
          'id': 'b1', 'name': 'Food', 'category_id': 'c1', 'category_slug': 'food',
          'amount': 1000000, 'currency': 'IDR', 'start_date': '2026-12-01', 'end_date': null,
          'recurrence': 'monthly', 'state': 'active', 'period_start': '2026-12-01',
          'period_end': '2026-12-31', 'spent': '1000001.00', 'remaining': '-1.00', 'pct': 100.0,
          'alert': 'exceeded', 'prev_spent': '400000.00',
        },
        {
          'id': 'b2', 'name': null, 'category_id': null, 'amount': 100, 'currency': 'USD',
          'start_date': '2027-02-01', 'recurrence': 'yearly', 'state': 'upcoming',
          'remaining': 100, 'alert': null,
        },
      ],
      'totals': [
        {'currency': 'IDR', 'allocated': 1000000, 'spent': 1000001, 'remaining': -1, 'pct': 100, 'count': 1},
      ],
    });
    expect(o.budgets.first.alert, BudgetAlert.exceeded);
    expect(o.budgets.first.progress, 1);
    expect(o.budgets.first.prevSpent, 400000);
    expect(o.budgets.last.state, BudgetState.upcoming);
    expect(o.budgets.last.recurrence, BudgetRecurrence.yearly);
    expect(o.alerts.length, 1);
    expect(o.totals.single.remaining, -1);
  });

  group('reports', () {
    final json = {
      'currency': 'IDR',
      'from': '2026-12-01',
      'to': '2026-12-31',
      'bucket': 'day',
      'generated_at': '2026-12-03T01:00:00Z',
      'summary': {'income': 10000000, 'expense': '2000000.00', 'net': 8000000, 'savings_rate': 80.0,
                  'transactions': 3, 'transfers': 1, 'avg_daily_expense': 64516.13},
      'expense_by_category': [
        {'category_id': 'c1', 'slug': 'food', 'name': 'Food', 'color_slot': 1, 'total': 1250000, 'n': 1},
        {'category_id': null, 'total': 750000, 'n': 1},
      ],
      'income_by_category': [],
      'series': [
        {'start': '2026-12-01', 'end': '2026-12-01', 'income': 10000000, 'expense': 1250000, 'net': 8750000, 'cumulative': 8750000},
        {'start': '2026-12-02', 'end': '2026-12-02', 'income': 0, 'expense': 750000, 'net': -750000, 'cumulative': 8000000},
      ],
      'monthly_trend': [],
      'category_trends': [],
      'comparisons': {
        'previous_period': {'income': 8000000, 'expense': 4000000},
        'month': {'income': 1, 'expense': 2, 'prev_income': 3, 'prev_expense': 4},
        'year': {'year': 2026, 'income': 1, 'expense': 2, 'prev_income': 3, 'prev_expense': 4},
      },
      'accounts': [{'name': 'Wallet', 'type': 'cash', 'balance': 100000}],
      'net_worth': {'accounts': 100000, 'owed_to_me': 500000, 'i_owe': 0, 'total': 600000},
      'budgets': [],
    };

    test('report parses server totals', () {
      final r = FinancialReport.fromJson(json);
      expect(r.expense, 2000000);
      expect(r.savingsRate, 80);
      expect(r.series.last.cumulative, 8000000);
      expect(r.previousPeriod.prevExpense, 4000000);
      expect(r.netWorth, 600000);
    });

    test('csv export has metadata, summary and every transaction', () {
      final r = FinancialReport.fromJson(json);
      final txns = [
        Txn(id: '1', type: TxnType.income, amount: 10000000, currency: 'IDR', date: DateTime(2026, 12, 1), account: null),
        Txn(id: '2', type: TxnType.expense, amount: 1250000, currency: 'IDR', date: DateTime(2026, 12, 1), account: null,
            description: 'Lunch, "big"'),
      ];
      final csv = String.fromCharCodes(
          ReportExport(report: r, transactions: txns, s: const S(), title: 'Monthly').csv());
      expect(csv, contains('Currency,IDR'));
      expect(csv, contains('Total expenses,"IDR 2,000,000"'));
      expect(csv, contains('"Lunch, ""big"""'));
      expect(csv, contains(',-1250000,IDR,'));
      expect(ReportExport(report: r, transactions: txns, s: const S(), title: 'M').xlsx(), isNotEmpty);
    });
  });

  test('receipt scan parsing is defensive', () {
    final r = ReceiptScan.fromJson({
      'merchant': ' Kopi Kenangan ',
      'date': '2026-12-02',
      'total': '45000',
      'currency': 'idr',
      'tax': 4500,
      'items': [
        {'name': 'Latte', 'quantity': 2, 'price': 20250},
        {'quantity': 1},
      ],
      'category': 'food',
      'confidence': 'high',
    });
    expect(r.merchant, 'Kopi Kenangan');
    expect(r.date, DateTime(2026, 12, 2));
    expect(r.total, 45000);
    expect(r.currency, 'IDR');
    expect(r.items.length, 1);
    expect(r.itemsAsNotes(), contains('2× Latte'));
    expect(ReceiptScan.fromJson({'currency': 'rupiah', 'date': 'yesterday'}).currency, isNull);
  });
}
