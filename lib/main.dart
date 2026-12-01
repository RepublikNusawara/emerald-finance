import 'package:flutter/material.dart';

import 'app.dart';
import 'core/auth/auth_controller.dart';
import 'core/auth/session_prefs.dart';
import 'core/services/supabase_service.dart';
import 'core/theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SessionPrefs.init();
  ThemeController.instance.restore();
  await SupabaseService.initialize();
  await AuthController.instance.init();
  runApp(const EmeraldFinanceApp());
}
