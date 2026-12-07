import 'package:flutter/material.dart';

import 'app.dart';
import 'core/auth/auth_controller.dart';
import 'core/auth/session_prefs.dart';
import 'core/i18n/locale_controller.dart';
import 'core/security/app_lock.dart';
import 'core/services/error_reporter.dart';
import 'core/services/supabase_service.dart';
import 'core/theme/theme_controller.dart';
import 'features/finance/data/finance_events.dart';
import 'features/currencies/data/fx_repository.dart';
import 'features/groups/data/group_repository.dart';
import 'features/finance/data/finance_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SessionPrefs.init();
  ThemeController.instance.restore();
  LocaleController.instance.restore();
  await SupabaseService.initialize();
  await AuthController.instance.init();
  await AppLock.instance.init();
  ErrorReporter.install();
  // Start realtime sync + cached accounts/categories.
  FinanceEvents.instance;
  GroupEvents.instance;
  // Keep market exchange rates fresh (server fetches only what is missing).
  void syncFx() {
    if (AuthController.instance.isSignedIn) FxRepository.sync();
  }
  AuthController.instance.addListener(syncFx);
  syncFx();
  FinanceStore.instance.load();
  runApp(const NayaraApp());
}
