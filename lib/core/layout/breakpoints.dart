import 'package:flutter/widgets.dart';

abstract final class Breakpoints {
  /// From this width the shell switches from bottom bar to side rail.
  static const double rail = 840;

  /// Max readable content width on tablets / web.
  static const double content = 720;

  static bool useRail(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= rail;

  static int gridColumns(double width) => width >= 600 ? 4 : 2;
}
