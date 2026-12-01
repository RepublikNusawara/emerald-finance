import 'package:flutter/material.dart';

import 'app.dart';
import 'core/auth/auth_controller.dart';
import 'core/auth/session_prefs.dart';
import 'core/i18n/locale_controller.dart';
import 'core/services/supabase_service.dart';
import 'core/theme/theme_controller.dart';
import 'features/finance/data/finance_events.dart';
import 'features/finance/data/finance_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SessionPrefs.init();
  ThemeController.instance.restore();
  LocaleController.instance.restore();
  await SupabaseService.initialize();
  await AuthController.instance.init();
  // Start realtime sync + cached accounts/categories.
  FinanceEvents.instance;
  FinanceStore.instance.load();
  runApp(const NayaraApp());
}
