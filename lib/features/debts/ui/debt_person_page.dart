import 'package:flutter/material.dart';

import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../../finance/data/finance_events.dart';
import '../data/debt_models.dart';
import '../data/debt_repository.dart';
import 'debt_detail_page.dart';
import 'debt_editor_page.dart';
import 'debt_visuals.dart';

/// One person's debt account: total at the top, every record with its date below.
class DebtPersonPage extends StatefulWidget {
  const DebtPersonPage({super.key, required this.name, required this.direction});

  final String name;
  final DebtDirection direction;

  static Future<void> open(BuildContext context, DebtPerson p) => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => DebtPersonPage(name: p.name, direction: p.direction)),
      );

  @override
  State<DebtPersonPage> createState() => _DebtPersonPageState();
}

class _DebtPersonPageState extends State<DebtPersonPage> {
  final _events = FinanceEvents.instance;
  DebtPerson? _person;
  String? _error;
  bool _loading = true;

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
      final key = debtPersonKey(widget.name);
      final all = await DebtRepository.debts();
      final mine = all.where((d) => d.direction == widget.direction && debtPersonKey(d.person) == key);
      final groups = DebtPerson.group(mine);
      if (!mounted) return;
      setState(() {
        _person = groups.isEmpty ? DebtPerson(name: widget.name, direction: widget.direction, debts: []) : groups.first;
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

  void _add() => DebtEditorPage.open(context, direction: widget.direction, person: _person?.name ?? widget.name);

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final person = _person;
    final owed = widget.direction == DebtDirection.owedToMe;
    final color = DebtVisuals.directionColor(context, widget.direction);

    Widget body;
    if (person == null) {
      body = AsyncStateView(loading: _loading, error: _error, onRetry: _load);
    } else {
      final out = person.outstanding;
      final currencies = out.keys.toList()..sort();
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconBadge(icon: DebtVisuals.directionIcon(widget.direction), color: color, size: 40),
                    AppSpacing.gapMd,
                    Expanded(
                      child: Text(
                        owed ? s.totalOwedToYouBy(person.name) : s.totalYouOweTo(person.name),
                        style: context.text.bodyMedium,
                      ),
                    ),
                  ],
                ),
                AppSpacing.gapMd,
                if (currencies.isEmpty)
                  Text(Money.format(0, 'IDR'), style: AppTypography.amount(size: 30, color: p.textTertiary))
                else
                  for (final c in currencies)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        Money.format(out[c]!, c),
                        style: AppTypography.amount(size: 30, color: out[c]! > 0 ? color : p.textTertiary),
                      ),
                    ),
                AppSpacing.gapSm,
                for (final c in currencies)
                  Text(
                    s.personDebtBreakdown(
                      Money.format(person.total[c]!, c),
                      Money.format(person.paid[c]!, c),
                    ),
                    style: context.text.bodySmall,
                  ),
                Text(s.personDebtRecords(person.debts.length, person.openCount), style: context.text.bodySmall),
              ],
            ),
          ),
          AppSpacing.gapXl,
          SectionHeader(title: s.debtHistory),
          if (person.debts.isEmpty)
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
              child: Column(
                children: [
                  for (final d in person.debts)
                    ListTile(
                      onTap: () => DebtDetailPage.open(context, d.id),
                      leading: IconBadge(icon: Icons.event_note_outlined, color: color),
                      title: Text(
                        DateLabels.short(d.borrowedOn, s),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        [
                          if (d.description != null) d.description!,
                          s.ofAmount(Money.format(d.amount, d.currency)),
                          DebtVisuals.dueText(s, d),
                        ].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: d.status == DebtStatus.overdue ? p.expense : null),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            Money.format(d.isOpen ? d.outstanding : d.amount, d.currency),
                            style: context.text.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: d.isOpen ? color : p.textTertiary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          DebtStatusChip(status: d.status),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    }

    return PageScaffold(
      title: widget.name,
      bottom: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: _add,
          icon: const Icon(Icons.add_rounded),
          label: Text(owed ? s.addReceivableFor(widget.name) : s.addDebtFor(widget.name)),
        ),
      ),
      children: [body],
    );
  }
}

/// One person account row: name, record count and outstanding total.
class DebtPersonTile extends StatelessWidget {
  const DebtPersonTile({super.key, required this.person, this.onTap});

  final DebtPerson person;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final color = DebtVisuals.directionColor(context, person.direction);
    final out = person.outstanding;
    final open = person.isOpen;
    final shown = open ? (out.entries.where((e) => e.value > 0).toList()) : person.total.entries.toList();
    final initials = person.name.trim().isEmpty ? '?' : person.name.trim()[0].toUpperCase();
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: color.faded(0.14),
        child: Text(initials, style: TextStyle(color: color, fontWeight: FontWeight.w800)),
      ),
      title: Text(person.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          person.direction == DebtDirection.owedToMe ? s.owesYou : s.youOweTo,
          s.personDebtRecords(person.debts.length, person.openCount),
        ].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: person.hasOverdue ? p.expense : null),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final e in shown.take(2))
            Text(
              Money.format(e.value, e.key),
              style: context.text.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: open ? color : p.textTertiary,
              ),
            ),
          if (!open) const DebtStatusChip(status: DebtStatus.paid),
        ],
      ),
    );
  }
}
