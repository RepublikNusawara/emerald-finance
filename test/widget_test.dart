import 'package:emerald_finance/core/config/env.dart';
import 'package:emerald_finance/core/constants/locale_data.dart';
import 'package:emerald_finance/core/finance/money.dart';
import 'package:emerald_finance/features/home/dashboard_filter.dart';
import 'package:emerald_finance/features/budgets/data/budget_models.dart';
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
}
