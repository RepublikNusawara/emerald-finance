import 'package:flutter/material.dart';

import '../../core/constants/locale_data.dart';
import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import '../finance/data/finance_events.dart';
import '../finance/ui/finance_visuals.dart';
import '../profile/data/profile_controller.dart';
import 'data/goal_repository.dart';

/// Multiple savings goals with progress and contribution history.
class SavingsGoalsPage extends StatefulWidget {
  const SavingsGoalsPage({super.key});

  @override
  State<SavingsGoalsPage> createState() => _SavingsGoalsPageState();
}

class _SavingsGoalsPageState extends State<SavingsGoalsPage> {
  final _events = FinanceEvents.instance;
  List<SavingsGoal>? _goals;
  String? _error;
  bool _loading = true;
  bool _showArchived = false;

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
      final g = await GoalRepository.goals();
      if (mounted) {
        setState(() {
          _goals = g;
          _error = null;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final goals = _goals;
    final active = goals?.where((g) => !g.archived).toList() ?? const <SavingsGoal>[];
    final archived = goals?.where((g) => g.archived).toList() ?? const <SavingsGoal>[];

    // Totals per currency.
    final totals = <String, (double, double)>{};
    for (final g in active) {
      final t = totals[g.currency] ?? (0, 0);
      totals[g.currency] = (t.$1 + g.saved, t.$2 + g.target);
    }

    return PageScaffold(
      title: s.savingsGoals,
      bottom: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => GoalEditorPage.open(context),
          icon: const Icon(Icons.add_rounded),
          label: Text(s.newGoal),
        ),
      ),
      children: [
        if (goals == null)
          AsyncStateView(loading: _loading, error: _error, onRetry: _load)
        else ...[
          for (final e in totals.entries) ...[
            AppCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.totalSaved, style: context.text.bodySmall),
                        Text(Money.format(e.value.$1, e.key), style: AppTypography.amount(size: 22, color: context.palette.income)),
                      ],
                    ),
                  ),
                  Text(s.ofTarget(Money.format(e.value.$2, e.key)), style: context.text.bodySmall),
                ],
              ),
            ),
            AppSpacing.gapSm,
          ],
          AppSpacing.gapMd,
          if (active.isEmpty)
            AppCard(
              child: PlaceholderState(
                icon: Icons.savings_outlined,
                title: s.noGoalsYet,
                message: s.noGoalsYetMsg,
                compact: true,
              ),
            )
          else
            for (final g in active) ...[
              GoalCard(goal: g, onTap: () => GoalDetailPage.open(context, g.id)),
              AppSpacing.gapSm,
            ],
          if (archived.isNotEmpty) ...[
            TextButton.icon(
              onPressed: () => setState(() => _showArchived = !_showArchived),
              icon: Icon(_showArchived ? Icons.expand_less_rounded : Icons.expand_more_rounded),
              label: Text(s.archivedGoals(archived.length)),
            ),
            if (_showArchived)
              for (final g in archived) ...[
                GoalCard(goal: g, onTap: () => GoalDetailPage.open(context, g.id)),
                AppSpacing.gapSm,
              ],
          ],
        ],
      ],
    );
  }
}

class GoalCard extends StatelessWidget {
  const GoalCard({super.key, required this.goal, this.onTap});

  final SavingsGoal goal;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final g = goal;
    final color = FinanceVisuals.slotColor(context, g.colorSlot ?? 1);
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBadge(icon: g.reached ? Icons.emoji_events_outlined : Icons.savings_outlined, color: color),
              AppSpacing.gapMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.name, style: context.text.titleSmall),
                    Text(
                      g.targetDate == null ? s.noTargetDate : s.targetBy(DateLabels.short(g.targetDate!, s)),
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              Text('${g.pct.toStringAsFixed(g.pct % 1 == 0 ? 0 : 1)}%',
                  style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: g.reached ? p.income : null)),
            ],
          ),
          AppSpacing.gapMd,
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: (g.pct / 100).clamp(0, 1).toDouble(),
              minHeight: 8,
              color: g.reached ? p.income : color,
              backgroundColor: p.surfaceMuted,
            ),
          ),
          AppSpacing.gapSm,
          Row(
            children: [
              Expanded(
                child: Text(s.spentOf(Money.format(g.saved, g.currency), Money.format(g.target, g.currency)),
                    style: context.text.bodySmall),
              ),
              if (g.monthlyNeeded != null)
                Text(s.perMonthNeeded(Money.format(g.monthlyNeeded!, g.currency)), style: context.text.bodySmall),
              if (g.reached) Text(s.goalReached, style: context.text.bodySmall?.copyWith(color: p.income)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Create / edit a goal.
class GoalEditorPage extends StatefulWidget {
  const GoalEditorPage({super.key, this.goal});

  final SavingsGoal? goal;

  static Future<void> open(BuildContext context, {SavingsGoal? goal}) => Navigator.of(context, rootNavigator: true)
      .push(MaterialPageRoute<void>(builder: (_) => GoalEditorPage(goal: goal)));

  @override
  State<GoalEditorPage> createState() => _GoalEditorPageState();
}

class _GoalEditorPageState extends State<GoalEditorPage> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _target;
  final _initial = TextEditingController();
  late final TextEditingController _notes;
  late String _currency;
  DateTime? _date;
  late int _color;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.goal != null;

  @override
  void initState() {
    super.initState();
    final g = widget.goal;
    _name = TextEditingController(text: g?.name ?? '');
    _currency = g?.currency ?? ProfileController.instance.profile?.currency ?? 'IDR';
    _target = TextEditingController(text: g == null ? '' : Money.toInput(g.target, g.currency));
    _notes = TextEditingController(text: g?.notes ?? '');
    _date = g?.targetDate;
    _color = g?.colorSlot ?? 1;
  }

  @override
  void dispose() {
    for (final c in [_name, _target, _initial, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await GoalRepository.save(
        id: widget.goal?.id,
        name: _name.text,
        target: Money.parse(_target.text, _currency)!,
        currency: _currency,
        targetDate: _date,
        colorSlot: _color,
        notes: _notes.text,
        initialBalance: _isEdit ? 0 : (Money.parse(_initial.text, _currency) ?? 0),
      );
      if (!mounted) return;
      AppToast.success(context, context.s.goalSaved);
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final locked = (widget.goal?.contributionCount ?? 0) > 0;
    return PageScaffold(
      title: _isEdit ? s.editGoal : s.newGoal,
      bottom: LoadingButton(label: s.save, loading: _saving, onPressed: _save),
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                label: s.goalName,
                controller: _name,
                hint: s.goalNameHint,
                icon: Icons.flag_outlined,
                textCapitalization: TextCapitalization.sentences,
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return s.isRequired(s.goalName);
                  if (t.length > 60) return s.vTooLong(60);
                  return null;
                },
              ),
              AppSpacing.gapLg,
              IgnorePointer(
                ignoring: locked,
                child: Opacity(
                  opacity: locked ? 0.6 : 1,
                  child: SelectField<String>(
                    label: s.currency,
                    initialValue: _currency,
                    options: [
                      for (final c in LocaleData.currencies)
                        SelectOption(value: c.code, label: '${c.code} · ${c.localName(s.code)}', leading: c.symbol),
                    ],
                    onChanged: (v) => setState(() => _currency = v),
                  ),
                ),
              ),
              AppSpacing.gapLg,
              TextFormField(
                controller: _target,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: s.targetAmount, suffixText: _currency),
                validator: (v) {
                  final a = Money.parse(v ?? '', _currency);
                  return a == null || a <= 0 ? s.vAmountInvalid : null;
                },
              ),
              OperatorRow(controller: _target),
              if (!_isEdit) ...[
                AppSpacing.gapLg,
                TextFormField(
                  controller: _initial,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: s.currentBalanceOptional, suffixText: _currency),
                  validator: (v) {
                    if ((v ?? '').trim().isEmpty) return null;
                    final a = Money.parse(v!, _currency);
                    return a == null || a < 0 ? s.vAmountInvalid : null;
                  },
                ),
                OperatorRow(controller: _initial),
              ],
              AppSpacing.gapLg,
              MenuGroup(children: [
                MenuTile(
                  icon: Icons.event_available_outlined,
                  title: s.targetDate,
                  subtitle: _date == null ? s.noTargetDate : DateLabels.short(_date!, s),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _date ?? DateTime.now().add(const Duration(days: 180)),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (d != null) setState(() => _date = d);
                  },
                  trailing: _date == null
                      ? null
                      : IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => _date = null)),
                ),
              ]),
              AppSpacing.gapLg,
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (var i = 1; i <= 8; i++)
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => setState(() => _color = i),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: FinanceVisuals.slotColor(context, i),
                          shape: BoxShape.circle,
                          border: _color == i ? Border.all(color: context.palette.textPrimary, width: 3) : null,
                        ),
                      ),
                    ),
                ],
              ),
              AppSpacing.gapLg,
              TextFormField(
                controller: _notes,
                maxLength: 500,
                decoration: InputDecoration(hintText: s.notesHint, prefixIcon: const Icon(Icons.notes_rounded)),
              ),
              Text(s.goalRecordNote, style: context.text.bodySmall),
              if (_error != null) ...[
                AppSpacing.gapLg,
                InlineMessage.error(_error!),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Goal progress + contribution history.
class GoalDetailPage extends StatefulWidget {
  const GoalDetailPage({super.key, required this.goalId});

  final String goalId;

  static Future<void> open(BuildContext context, String id) => Navigator.of(context, rootNavigator: true)
      .push(MaterialPageRoute<void>(builder: (_) => GoalDetailPage(goalId: id)));

  @override
  State<GoalDetailPage> createState() => _GoalDetailPageState();
}

class _GoalDetailPageState extends State<GoalDetailPage> {
  final _events = FinanceEvents.instance;
  SavingsGoal? _g;
  List<Contribution> _items = const [];
  String? _error;
  bool _loading = true;
  bool _gone = false;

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
    if (_gone) return;
    try {
      final r = await Future.wait([GoalRepository.goal(widget.goalId), GoalRepository.contributions(widget.goalId)]);
      if (mounted) {
        setState(() {
          _g = r[0] as SavingsGoal;
          _items = r[1] as List<Contribution>;
          _error = null;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _contribute({required bool withdraw}) async {
    final s = context.s;
    final g = _g!;
    final amount = TextEditingController();
    final note = TextEditingController();
    DateTime date = DateTime.now();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(withdraw ? s.withdraw : s.addMoney),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amount,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: s.amount, suffixText: g.currency),
              ),
              TextField(controller: note, maxLength: 200, decoration: InputDecoration(hintText: s.paymentNoteHint)),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: Text(DateLabels.short(date, s)),
                onTap: () async {
                  final d = await showDatePicker(
                      context: ctx, initialDate: date, firstDate: DateTime(2000), lastDate: DateTime.now());
                  if (d != null) set(() => date = d);
                },
              ),
              if (withdraw) Text(s.withdrawNote(Money.format(g.saved, g.currency)), style: ctx.text.bodySmall),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.save)),
          ],
        ),
      ),
    );
    final a = Money.parse(amount.text, g.currency);
    final n = note.text;
    amount.dispose();
    note.dispose();
    if (ok != true || !mounted) return;
    if (a == null || a <= 0) {
      AppToast.error(context, s.vAmountInvalid);
      return;
    }
    try {
      await GoalRepository.addContribution(
          goalId: g.id, amount: withdraw ? -a : a, currency: g.currency, date: date, note: n);
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    }
  }

  Future<void> _menu(String v) async {
    final s = context.s;
    final g = _g!;
    switch (v) {
      case 'edit':
        await GoalEditorPage.open(context, goal: g);
      case 'archive':
        await GoalRepository.setArchived(g.id, !g.archived);
      case 'delete':
        final ok = await confirmDialog(context,
            title: s.deleteGoalQ, message: s.deleteGoalMsg, confirmLabel: s.delete, destructive: true);
        if (!ok || !mounted) return;
        _gone = true;
        try {
          await GoalRepository.delete(g.id);
          if (mounted) Navigator.of(context).pop();
        } catch (e) {
          _gone = false;
          if (mounted) AppToast.error(context, '$e');
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final g = _g;
    if (g == null) {
      return PageScaffold(title: s.savingsGoals, children: [AsyncStateView(loading: _loading, error: _error, onRetry: _load)]);
    }
    return PageScaffold(
      title: g.name,
      actions: [
        PopupMenuButton<String>(
          onSelected: _menu,
          itemBuilder: (_) => [
            PopupMenuItem(value: 'edit', child: Text(s.edit)),
            PopupMenuItem(value: 'archive', child: Text(g.archived ? s.restore : s.archive)),
            PopupMenuItem(value: 'delete', child: Text(s.delete)),
          ],
        ),
      ],
      bottom: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: g.saved > 0 ? () => _contribute(withdraw: true) : null,
              icon: const Icon(Icons.remove_rounded),
              label: Text(s.withdraw),
            ),
          ),
          AppSpacing.gapMd,
          Expanded(
            child: FilledButton.icon(
              onPressed: () => _contribute(withdraw: false),
              icon: const Icon(Icons.add_rounded),
              label: Text(s.addMoney),
            ),
          ),
        ],
      ),
      children: [
        GoalCard(goal: g),
        AppSpacing.gapLg,
        MenuGroup(children: [
          MenuTile(icon: Icons.flag_outlined, title: s.targetAmount, subtitle: Money.format(g.target, g.currency)),
          MenuTile(icon: Icons.savings_outlined, title: s.currentBalance, subtitle: Money.format(g.saved, g.currency)),
          MenuTile(icon: Icons.hourglass_bottom_rounded, title: s.remainingToGoal, subtitle: Money.format(g.remaining, g.currency)),
          MenuTile(
            icon: Icons.event_available_outlined,
            title: s.targetDate,
            subtitle: g.targetDate == null ? s.noTargetDate : DateLabels.short(g.targetDate!, s),
          ),
          if (g.monthlyNeeded != null)
            MenuTile(icon: Icons.trending_up_rounded, title: s.monthlyNeededLabel, subtitle: Money.format(g.monthlyNeeded!, g.currency)),
        ]),
        if (g.notes != null) ...[
          AppSpacing.gapLg,
          AppCard(child: Text(g.notes!, style: context.text.bodyMedium)),
        ],
        AppSpacing.gapXl,
        SectionHeader(title: s.contributionHistory),
        if (_items.isEmpty)
          AppCard(child: Text(s.noContributions, style: context.text.bodyMedium))
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final c in _items)
                  ListTile(
                    leading: Icon(c.amount >= 0 ? Icons.add_circle_outline : Icons.remove_circle_outline,
                        color: c.amount >= 0 ? p.income : p.expense),
                    title: Text('${c.amount >= 0 ? '+' : '−'}${Money.format(c.amount.abs(), g.currency)}'),
                    subtitle: Text([DateLabels.short(c.date, s), if (c.note != null) c.note!].join(' · ')),
                    trailing: IconButton(
                      tooltip: s.delete,
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () async {
                        try {
                          await GoalRepository.deleteContribution(c.id);
                        } catch (e) {
                          if (context.mounted) AppToast.error(context, '$e');
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
