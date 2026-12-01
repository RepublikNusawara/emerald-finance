import '../i18n/locale_controller.dart';
import '../i18n/strings.dart';

/// Tiny dependency-free, localized date helpers.
abstract final class DateLabels {
  static String greeting(DateTime now, [S? s]) {
    final t = s ?? currentStrings;
    final h = now.hour;
    if (h < 12) return t.goodMorning;
    if (h < 18) return t.goodAfternoon;
    return t.goodEvening;
  }

  /// e.g. "Tuesday, 1 Dec" / "Selasa, 1 Des"
  static String longDay(DateTime d, [S? s]) {
    final t = s ?? currentStrings;
    return '${t.weekdays[d.weekday - 1]}, ${d.day} ${t.monthsShort[d.month - 1]}';
  }

  /// e.g. "1 Dec 2026" / "1 Des 2026"
  static String short(DateTime d, [S? s]) {
    final t = s ?? currentStrings;
    return '${d.day} ${t.monthsShort[d.month - 1]} ${d.year}';
  }
}
