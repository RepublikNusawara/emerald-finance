import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/constants/app_info.dart';
import 'core/i18n/locale_controller.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';

class EmeraldFinanceApp extends StatelessWidget {
  const EmeraldFinanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    final language = LocaleController.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([theme, language]),
      builder: (context, _) => MaterialApp.router(
        title: AppInfo.name,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: theme.value,
        locale: language.locale,
        supportedLocales: const [Locale('en'), Locale('id')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: appRouter,
        builder: (context, child) => StringsScope(
          strings: language.strings,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}
