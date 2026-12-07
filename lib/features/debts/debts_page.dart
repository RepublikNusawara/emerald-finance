import 'package:flutter/material.dart';

import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/widgets.dart';
import '../finance/data/finance_events.dart';
import '../profile/data/profile_controller.dart';
import 'data/debt_models.dart';
import 'data/debt_repository.dart';
import 'ui/debt_detail_page.dart';
import 'ui/debt_editor_page.dart';
import 'ui/debt_person_page.dart';
import 'ui/debt_visuals.dart';

enum _Filter { all, owedToMe, iOwe }

/// Personal debts & lending dashboard. Separate from group settlements.
class DebtsPage extends StatefulWidget {
  const DebtsPage({super.key});

  @override
  State<DebtsPage> createState() => _DebtsPageState();
}

class _DebtsPageState extends State<DebtsPage> {
  final _events = FinanceEvents.instance;
  List<Debt>? _debts;
  DebtsOverview? _overview;
  String? _error;
  bool _loading = true;
  _Filter _filter = _Filter.all;
  bool _showPaid = false;

  @override
  void initState() {
    super.initState();
    _events.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _events.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([DebtRepository.debts(), DebtRepository.overview()]);
      if (!mounted) return;
      setState(() {
        _debts = r[0] as List<Debt>;
        _overview = r[1] as DebtsOverview;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  void _open(Debt d) => DebtDetailPage.open(context, d.id);

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final debts = _debts;
    final o = _overview;

    Widget body;
    if (debts == null || o == null) {
      body = AsyncStateView(loading: _loading, error: _error, onRetry: _load);
    } else {
      bool keep(Debt d) => switch (_filter) {
            _Filter.all => true,
            _Filter.owedToMe => d.direction == DebtDirection.owedToMe,
            _Filter.iOwe => d.direction == DebtDirection.iOwe,
          };
      final people = DebtPerson.group(debts.where(keep));
      final open = people.where((x) => x.isOpen).toList();
      final paid = people.where((x) => !x.isOpen).toList();
      final overdue = debts.where((d) => d.status == DebtStatus.overdue).toList();
      final reminders = debts
          .where((d) => d.reminderDue && d.status != DebtStatus.overdue)
          .toList()
        ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
      final upcoming = debts
          .where((d) =>
              d.isOpen &&
              !d.reminderDue &&
              d.daysLeft != null &&
              d.daysLeft! >= 0 &&
              d.daysLeft! <= 30)
          .toList();
      final totals = o.totals.isEmpty
          ? [
              DebtTotals(
                currency: ProfileController.instance.profile?.currency ?? 'IDR',
                owedToMe: 0,
                iOwe: 0,
                overdueOwedToMe: 0,
                overdueIOwe: 0,
                openCount: 0,
              )
            ]
          : o.totals;

      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ---------------------------------------- Totals per currency
          for (final t in totals) ...[
            Row(
              children: [
                Expanded(
                  child: _TotalCard(
                    label: s.owedToYou,
                    value: Money.format(t.owedToMe, t.currency),
                    color: p.income,
                    icon: Icons.south_west_rounded,
                    note: t.overdueOwedToMe > 0 ? s.overdueAmount(Money.format(t.overdueOwedToMe, t.currency)) : null,
                  ),
                ),
                AppSpacing.gapMd,
                Expanded(
                  child: _TotalCard(
                    label: s.youOwe,
                    value: Money.format(t.iOwe, t.currency),
                    color: p.expense,
                    icon: Icons.north_east_rounded,
                    note: t.overdueIOwe > 0 ? s.overdueAmount(Money.format(t.overdueIOwe, t.currency)) : null,
                  ),
                ),
              ],
            ),
            AppSpacing.gapMd,
          ],
          AppCard(
            child: Row(
              children: [
                Expanded(child: _Count(label: s.outstandingDebts, value: '${o.openCount}')),
                Expanded(
                  child: _Count(
                    label: s.overdue,
                    value: '${o.overdueCount}',
                    color: o.overdueCount > 0 ? p.expense : null,
                  ),
                ),
                Expanded(
                  child: _Count(
                    label: s.dueSoon,
                    value: '${o.reminderCount}',
                    color: o.reminderCount > 0 ? p.warning : null,
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.gapSm,
          Text(s.debtsSeparateNote, style: context.text.bodySmall),

          // ---------------------------------------- Attention
          if (overdue.isNotEmpty) ...[
            AppSpacing.gapXl,
            SectionHeader(title: s.overdueDebts),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [for (final d in overdue) DebtTile(debt: d, onTap: () => _open(d))]),
            ),
          ],
          if (reminders.isNotEmpty) ...[
            AppSpacing.gapXl,
            SectionHeader(title: s.reminders),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final d in reminders)
                    ListTile(
                      onTap: () => _open(d),
                      leading: Icon(Icons.notifications_active_outlined, color: p.warning),
                      title: Text(d.direction == DebtDirection.owedToMe
                          ? s.reminderCollect(d.person, Money.format(d.outstanding, d.currency))
                          : s.reminderPay(d.person, Money.format(d.outstanding, d.currency))),
                      subtitle: Text(DebtVisuals.dueText(s, d)),
                    ),
                ],
              ),
            ),
          ],
          if (upcoming.isNotEmpty) ...[
            AppSpacing.gapXl,
            SectionHeader(title: s.upcomingPayments),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [for (final d in upcoming) DebtTile(debt: d, onTap: () => _open(d))]),
            ),
          ],

          // ---------------------------------------- All records
          AppSpacing.gapXl,
          SegmentedButton<_Filter>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: _Filter.all, label: Text(s.filterAll)),
              ButtonSegment(value: _Filter.owedToMe, label: Text(s.moneyOwedToMe)),
              ButtonSegment(value: _Filter.iOwe, label: Text(s.moneyIOwe)),
            ],
            selected: {_filter},
            onSelectionChanged: (v) => setState(() => _filter = v.first),
          ),
          AppSpacing.gapMd,
          SectionHeader(title: s.debtPeople),
          if (open.isEmpty)
            AppCard(
              child: PlaceholderState(
                icon: Icons.handshake_outlined,
                title: s.allClear,
                message: s.allClearMsg,
                compact: true,
              ),
            )
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (final x in open) DebtPersonTile(person: x, onTap: () => DebtPersonPage.open(context, x)),
              ]),
            ),
          if (paid.isNotEmpty) ...[
            AppSpacing.gapMd,
            TextButton.icon(
              onPressed: () => setState(() => _showPaid = !_showPaid),
              icon: Icon(_showPaid ? Icons.expand_less_rounded : Icons.expand_more_rounded),
              label: Text(s.paidPeopleCount(paid.length)),
            ),
            if (_showPaid)
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final x in paid) DebtPersonTile(person: x, onTap: () => DebtPersonPage.open(context, x)),
                ]),
              ),
          ],
        ],
      );
    }

    return PageScaffold(
      title: s.debts,
      bottom: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => DebtEditorPage.open(
            context,
            direction: _filter == _Filter.iOwe ? DebtDirection.iOwe : DebtDirection.owedToMe,
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text(s.recordDebt),
        ),
      ),
      children: [body],
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.label, required this.value, required this.color, required this.icon, this.note});

  final String label;
  final String value;
  final Color color;
  final IconData icon;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon: icon, color: color, size: 36),
          AppSpacing.gapMd,
          Text(label, style: context.text.bodySmall),
          const SizedBox(height: AppSpacing.xxs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: AppTypography.amount(size: 20, color: color)),
          ),
          if (note != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(note!, style: context.text.labelSmall?.copyWith(color: context.palette.expense)),
          ],
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: context.text.titleLarge?.copyWith(color: color, fontWeight: FontWeight.w700)),
        const SizedBox(height: AppSpacing.xxs),
        Text(label, style: context.text.bodySmall, textAlign: TextAlign.center),
      ],
    );
  }
}
