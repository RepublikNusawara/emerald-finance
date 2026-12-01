import 'package:emerald_finance/core/config/env.dart';
import 'package:emerald_finance/core/constants/locale_data.dart';
import 'package:emerald_finance/core/finance/money.dart';
import 'package:emerald_finance/features/home/dashboard_filter.dart';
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
}
