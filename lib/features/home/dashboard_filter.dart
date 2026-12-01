import 'package:flutter/material.dart';

import '../../core/i18n/strings.dart';
import '../../core/utils/date_labels.dart';

enum RangePreset { thisWeek, thisMonth, lastMonth, thisYear, custom }

/// Inclusive date range used by the dashboard.
@immutable
class DashboardRange {
  const DashboardRange(this.preset, this.from, this.to);

  final RangePreset preset;
  final DateTime from;
  final DateTime to;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  factory DashboardRange.preset(RangePreset p, {DateTime? now}) {
    final n = _day(now ?? DateTime.now());
    switch (p) {
      case RangePreset.thisWeek:
        final start = n.subtract(Duration(days: n.weekday - 1));
        return DashboardRange(p, start, start.add(const Duration(days: 6)));
      case RangePreset.thisMonth:
        return DashboardRange(
            p, DateTime(n.year, n.month, 1), DateTime(n.year, n.month + 1, 0));
      case RangePreset.lastMonth:
        return DashboardRange(p, DateTime(n.year, n.month - 1, 1),
            DateTime(n.year, n.month, 0));
      case RangePreset.thisYear:
        return DashboardRange(
            p, DateTime(n.year, 1, 1), DateTime(n.year, 12, 31));
      case RangePreset.custom:
        return DashboardRange(p, n, n);
    }
  }

  String label(S s) => switch (preset) {
        RangePreset.thisWeek => s.rangeThisWeek,
        RangePreset.thisMonth => s.rangeThisMonth,
        RangePreset.lastMonth => s.rangeLastMonth,
        RangePreset.thisYear => s.rangeThisYear,
        RangePreset.custom =>
          '${DateLabels.short(from, s)} – ${DateLabels.short(to, s)}',
      };
}
