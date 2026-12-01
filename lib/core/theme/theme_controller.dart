import 'package:flutter/material.dart';

/// App-wide theme mode. Persistence is added with user preferences later.
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController._() : super(ThemeMode.system);

  static final ThemeController instance = ThemeController._();

  void setMode(ThemeMode mode) => value = mode;
}
