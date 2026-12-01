import 'package:emerald_finance/core/config/env.dart';
import 'package:emerald_finance/core/constants/locale_data.dart';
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
}
