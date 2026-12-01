import 'package:emerald_finance/core/config/env.dart';
import 'package:emerald_finance/core/router/app_routes.dart';
import 'package:emerald_finance/core/utils/date_labels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('greeting follows time of day', () {
    expect(DateLabels.greeting(DateTime(2026, 1, 1, 8)), 'Good morning');
    expect(DateLabels.greeting(DateTime(2026, 1, 1, 14)), 'Good afternoon');
    expect(DateLabels.greeting(DateTime(2026, 1, 1, 21)), 'Good evening');
  });

  test('group details path', () {
    expect(AppRoutes.groupDetails('abc'), '/groups/abc');
  });

  test('env empty without dart-define', () {
    expect(Env.hasSupabase, isFalse);
  });
}
