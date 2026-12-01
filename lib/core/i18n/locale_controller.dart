import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../auth/session_prefs.dart';
import 'strings.dart';

/// Current app language ('en' | 'id').
/// Source of truth: the signed-in user's profile; before sign-in, the last
/// choice on this device, otherwise the phone's language.
class LocaleController extends ValueNotifier<String> {
  LocaleController._() : super('en');

  static final LocaleController instance = LocaleController._();

  static const supported = ['en', 'id'];

  static const S _en = S();
  static const S _id = SId();

  static S stringsFor(String code) => code == 'id' ? _id : _en;

  S get strings => stringsFor(value);

  Locale get locale => Locale(value);

  void restore() {
    final saved = SessionPrefs.language;
    if (saved != null && supported.contains(saved)) {
      value = saved;
      return;
    }
    final device = ui.PlatformDispatcher.instance.locale.languageCode;
    value = supported.contains(device) ? device : 'en';
  }

  void setLanguage(String code) {
    if (!supported.contains(code)) return;
    value = code;
    SessionPrefs.setLanguage(code);
  }
}

/// Strings for code without a BuildContext (errors, validators…).
S get currentStrings => LocaleController.instance.strings;

/// Makes the current [S] available to every widget and rebuilds
/// dependents when the language changes.
class StringsScope extends InheritedWidget {
  const StringsScope({super.key, required this.strings, required super.child});

  final S strings;

  @override
  bool updateShouldNotify(StringsScope oldWidget) =>
      oldWidget.strings.code != strings.code;
}

extension StringsContext on BuildContext {
  S get s =>
      dependOnInheritedWidgetOfExactType<StringsScope>()?.strings ??
      currentStrings;
}
