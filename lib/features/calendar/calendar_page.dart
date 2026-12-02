import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/auth/auth_errors.dart';
import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/i18n/strings.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import '../debts/ui/debt_detail_page.dart';
import '../finance/data/finance_events.dart';

class CalendarEvent {
  const CalendarEvent({
    required this.date,
    required this.kind,
    required this.title,
    required this.amount,
    required this.currency,
    required this.refId,
    this.frequency,
    this.direction,
  });

  factory CalendarEvent.fromJson(Map<String, dynamic> j) {
    final d = DateTime.parse('${j['date']}');
    return CalendarEvent(
      date: DateTime(d.year, d.month, d.day),
      kind: j['kind'] as String,
      title: j['title'] as String,
      amount: (j['amount'] as num).toDouble(),
      currency: j['currency'] as String,
      refId: j['ref_id'] as String,
      frequency: j['frequency'] as String?,
      direction: j['direction'] as String?,
    );
  }

  final DateTime date;
  final String kind; // income | bill | subscription | debt | goal
  final String title;
  final double amount;
  final String currency;
  final String refId;
  final String? frequency;
  final String? direction;
}

/// Income schedules, bills, subscriptions, debt deadlines and goal dates.
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  final _events = FinanceEvents.instance;
  late DateTime _month;
  late DateTime _selected;
  List<CalendarEvent> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _month = DateTime(n.year, n.month, 1);
    _selected = DateTime(n.year, n.month, n.day);
    _events.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _events.removeListener(_load);
    super.dispose();
  }

  String _d(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    final from = _month;
    final to = DateTime(_month.year, _month.month + 1, 0);
    try {
      final rows = await SupabaseService.require
          .rpc('financial_calendar', params: {'p_from': _d(from), 'p_to': _d(to)}) as List;
      if (!mounted) return;
      setState(() {
        _items = [for (final r in rows) CalendarEvent.fromJson(r as Map<String, dynamic>)];
        _loading = false;
        _error = null;
      });
    } on PostgrestException catch (e) {
      if (mounted) setState(() => _error = AuthErrors.message(e));
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  void _shift(int m) {
    setState(() {
      _month = DateTime(_month.year, _month.month + m, 1);
      _selected = _month;
      _loading = true;
    });
    _load();
  }

  static Color kindColor(BuildContext context, String kind) {
    final p = context.palette;
    return switch (kind) {
      'income' => p.income,
      'bill' => p.warning,
      'subscription' => p.info,
      'debt' => p.expense,
      _ => AppColors.violet500,
    };
  }

  static IconData kindIcon(String kind) => switch (kind) {
        'income' => Icons.south_west_rounded,
        'bill' => Icons.receipt_long_outlined,
        'subscription' => Icons.autorenew_rounded,
        'debt' => Icons.handshake_outlined,
        _ => Icons.savings_outlined,
      };

  static String kindName(S s, CalendarEvent e) => switch (e.kind) {
        'income' => s.ckIncome,
        'bill' => s.ckBill,
        'subscription' => s.ckSubscription,
        'debt' => e.direction == 'owed_to_me' ? s.ckDebtIn : s.ckDebtOut,
        _ => s.ckGoal,
      };

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final first = _month;
    final days = DateTime(first.year, first.month + 1, 0).day;
    final lead = first.weekday - 1; // Monday first
    final today = DateTime.now();
    final t0 = DateTime(today.year, today.month, today.day);
    final byDay = <int, List<CalendarEvent>>{};
    for (final e in _items) {
      byDay.putIfAbsent(e.date.day, () => []).add(e);
    }
    final selectedEvents = _items.where((e) => e.date == _selected).toList();

    return PageScaffold(
      title: s.financialCalendar,
      children: [
        AppCard(
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left_rounded)),
                  Expanded(
                    child: Text(
                      '${s.monthsLong[first.month - 1]} ${first.year}',
                      textAlign: TextAlign.center,
                      style: context.text.titleSmall,
                    ),
                  ),
                  IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right_rounded)),
                ],
              ),
              AppSpacing.gapSm,
              Row(
                children: [
                  for (final w in s.weekdaysShort)
                    Expanded(child: Text(w, textAlign: TextAlign.center, style: context.text.labelSmall)),
                ],
              ),
              AppSpacing.gapXs,
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 0.9,
                children: [
                  for (var i = 0; i < lead; i++) const SizedBox(),
                  for (var d = 1; d <= days; d++)
                    () {
                      final date = DateTime(first.year, first.month, d);
                      final ev = byDay[d] ?? const [];
                      final sel = date == _selected;
                      final isToday = date == t0;
                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => _selected = date),
                        child: Container(
                          margin: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: sel ? context.colors.primary.withAlpha(30) : null,
                            borderRadius: BorderRadius.circular(10),
                            border: isToday ? Border.all(color: context.colors.primary) : null,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('$d', style: context.text.bodyMedium?.copyWith(fontWeight: sel ? FontWeight.w700 : null)),
                              const SizedBox(height: 2),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  for (final k in {for (final e in ev) e.kind}.take(4))
                                    Container(
                                      width: 6,
                                      height: 6,
                                      margin: const EdgeInsets.symmetric(horizontal: 1),
                                      decoration: BoxDecoration(color: kindColor(context, k), shape: BoxShape.circle),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }(),
                ],
              ),
              AppSpacing.gapSm,
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final k in ['income', 'bill', 'subscription', 'debt', 'goal'])
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(kindIcon(k), size: 14, color: kindColor(context, k)),
                      const SizedBox(width: 4),
                      Text(
                        switch (k) {
                          'income' => s.ckIncome,
                          'bill' => s.ckBill,
                          'subscription' => s.ckSubscription,
                          'debt' => s.ckDebt,
                          _ => s.ckGoal,
                        },
                        style: context.text.labelSmall,
                      ),
                    ]),
                ],
              ),
            ],
          ),
        ),
        AppSpacing.gapLg,
        SectionHeader(title: DateLabels.longDay(_selected, s)),
        if (_error != null)
          AsyncStateView(loading: false, error: _error, onRetry: _load)
        else if (_loading)
          const AsyncStateView(loading: true, error: null, onRetry: _noop)
        else if (selectedEvents.isEmpty)
          AppCard(child: Text(s.nothingScheduled, style: context.text.bodyMedium))
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final e in selectedEvents)
                  ListTile(
                    onTap: e.kind == 'debt' ? () => DebtDetailPage.open(context, e.refId) : null,
                    leading: IconBadge(icon: kindIcon(e.kind), color: kindColor(context, e.kind)),
                    title: Text(e.title),
                    subtitle: Text([kindName(s, e), if (e.frequency != null) s.frequencyName(e.frequency!)].join(' · ')),
                    trailing: Text(
                      Money.format(e.amount, e.currency),
                      style: context.text.titleSmall?.copyWith(
                        color: e.kind == 'income' ? p.income : null,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        AppSpacing.gapXl,
        SectionHeader(title: s.thisMonthSchedule),
        if (_items.isEmpty && !_loading)
          AppCard(child: Text(s.nothingScheduledMonth, style: context.text.bodyMedium))
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final e in _items)
                  ListTile(
                    dense: true,
                    onTap: () => setState(() => _selected = e.date),
                    leading: Icon(kindIcon(e.kind), color: kindColor(context, e.kind), size: 20),
                    title: Text(e.title),
                    subtitle: Text('${DateLabels.short(e.date, s)} · ${kindName(s, e)}'),
                    trailing: Text(Money.format(e.amount, e.currency), style: context.text.labelLarge),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  static void _noop() {}
}
