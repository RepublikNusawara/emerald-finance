import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../../finance/data/finance_store.dart';
import '../../finance/data/models.dart';
import '../../finance/ui/attachment_picker.dart';
import '../../finance/ui/finance_visuals.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';
import 'group_visuals.dart';

/// Add or edit a shared expense. The preview mirrors the server's split
/// maths; the server recomputes and validates everything on save.
class GroupExpenseForm extends StatefulWidget {
  const GroupExpenseForm({super.key, required this.group, this.existing});

  final GroupOverview group;
  final GroupExpenseDetail? existing;

  static Future<void> open(BuildContext context, {required GroupOverview group, GroupExpenseDetail? existing}) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => GroupExpenseForm(group: group, existing: existing)),
      );

  /// Splits [amountMinor] by [weights] with the largest-remainder method —
  /// the same rule the database uses.
  static Map<String, int> splitMinor(int amountMinor, Map<String, double> weights) {
    final total = weights.values.fold<double>(0, (a, b) => a + b);
    if (total <= 0 || weights.isEmpty) return {};
    final raw = <String, double>{};
    final floor = <String, int>{};
    weights.forEach((k, w) {
      final r = amountMinor * w / total;
      raw[k] = r;
      floor[k] = (r + 1e-9).floor();
    });
    var rest = amountMinor - floor.values.fold<int>(0, (a, b) => a + b);
    final keys = weights.keys.toList();
    final order = List<int>.generate(keys.length, (i) => i)
      ..sort((a, b) {
        final fa = raw[keys[a]]! - floor[keys[a]]!;
        final fb = raw[keys[b]]! - floor[keys[b]]!;
        final c = fb.compareTo(fa);
        return c != 0 ? c : a.compareTo(b);
      });
    for (final i in order) {
      if (rest <= 0) break;
      floor[keys[i]] = floor[keys[i]]! + 1;
      rest--;
    }
    return floor;
  }

  @override
  State<GroupExpenseForm> createState() => _GroupExpenseFormState();
}

class _GroupExpenseFormState extends State<GroupExpenseForm> {
  final _form = GlobalKey<FormState>();
  final _store = FinanceStore.instance;
  late final TextEditingController _amount;
  late final TextEditingController _description;
  late final TextEditingController _notes;
  late String _paidBy;
  late DateTime _date;
  String? _categoryId;
  late SplitMethod _method;
  final Set<String> _selected = {};
  final Map<String, TextEditingController> _exact = {};

  /// Exact-amount boxes the user typed in; all others are filled automatically
  /// with an even split of what is left.
  final Set<String> _exactManual = {};
  final Map<String, TextEditingController> _percent = {};
  final Map<String, TextEditingController> _shares = {};
  TextEditingController? _active; // last-focused split field (for the operator bar)
  late List<String> _keptReceipts = [...?widget.existing?.receiptPaths];
  List<PickedAttachment> _newReceipts = [];
  bool _saving = false;
  String? _error;

  GroupOverview get _g => widget.group;
  String get _cur => _g.currency;
  int get _dec => Money.decimalsFor(_cur);
  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _amount = TextEditingController(text: e == null ? '' : Money.toInput(e.amount, _cur))
      ..addListener(_onAmountChanged);
    _description = TextEditingController(text: e?.description ?? '');
    _notes = TextEditingController(text: e?.notes ?? '');
    _paidBy = e?.paidBy ?? _g.me;
    if (_g.member(_paidBy) == null) _paidBy = _g.me;
    _date = e?.date ?? DateTime.now();
    _categoryId = e?.categoryId;
    _method = e?.method ?? SplitMethod.equal;

    final inputs = {for (final sp in e?.splits ?? const <SplitShare>[]) sp.userId: sp};
    for (final m in _g.activeMembers) {
      final sp = inputs[m.userId];
      _exact[m.userId] = TextEditingController(
          text: e?.method == SplitMethod.exact && sp != null ? Money.toInput(sp.share, _cur) : '')
        ..addListener(_refresh);
      _percent[m.userId] = TextEditingController(
          text: e?.method == SplitMethod.percentage && sp?.input != null ? _fmt(sp!.input!) : '')
        ..addListener(_refresh);
      _shares[m.userId] = TextEditingController(
          text: e?.method == SplitMethod.shares && sp?.input != null
              ? _fmt(sp!.input!)
              : (e?.method == SplitMethod.shares ? '' : '1'))
        ..addListener(_refresh);
      if (e == null || sp != null) _selected.add(m.userId);
    }
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString().replaceFirst(RegExp(r'0+$'), '');

  void _refresh() => setState(() {});

  String _lastAmount = '';

  void _onAmountChanged() {
    if (_amount.text != _lastAmount) {
      _lastAmount = _amount.text;
      if (_method == SplitMethod.exact) _rebalanceExact();
    }
    _refresh();
  }

  void _onExactTyped(String id, String text) {
    if (text.trim().isEmpty) {
      _exactManual.remove(id);
    } else {
      _exactManual.add(id);
    }
    _rebalanceExact();
  }

  /// Splits (total − typed amounts) evenly over the boxes the user did not type
  /// in. Leftover cents go to the first people so the sum always matches.
  void _rebalanceExact() {
    final amount = Money.parse(_amount.text, _cur);
    final auto = [for (final m in _g.activeMembers) if (!_exactManual.contains(m.userId)) m.userId];
    if (auto.isEmpty) return;
    if (amount == null || amount <= 0) {
      for (final id in auto) {
        _exact[id]!.text = '';
      }
      return;
    }
    var typed = 0;
    for (final id in _exactManual) {
      typed += _toMinor(Money.parse(_exact[id]?.text ?? '', _cur) ?? 0);
    }
    final rest = _toMinor(amount) - typed;
    final each = rest > 0 ? rest ~/ auto.length : 0;
    var extra = rest > 0 ? rest - each * auto.length : 0;
    for (final id in auto) {
      var v = each;
      if (extra > 0) {
        v++;
        extra--;
      }
      final text = v > 0 ? Money.toInput(_fromMinor(v), _cur) : '';
      if (_exact[id]!.text != text) _exact[id]!.text = text;
    }
  }

  void _setMethod(SplitMethod m) => setState(() {
        _method = m;
        // Fresh exact split: start from an even split that updates as you type.
        if (m == SplitMethod.exact && _exact.values.every((c) => c.text.trim().isEmpty)) {
          _exactManual.clear();
          _rebalanceExact();
        }
      });

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    _notes.dispose();
    for (final c in [..._exact.values, ..._percent.values, ..._shares.values]) {
      c.dispose();
    }
    super.dispose();
  }

  double? _num(String v) {
    final t = v.trim().replaceAll(' ', '').replaceAll(',', '.');
    if (t.isEmpty) return null;
    return double.tryParse(t);
  }

  int _toMinor(double v) => (v * math.pow(10, _dec)).round();
  double _fromMinor(int v) => v / math.pow(10, _dec);

  /// Values sent to the server for the current method.
  Map<String, double> _values() {
    switch (_method) {
      case SplitMethod.equal:
        return {for (final m in _g.activeMembers) m.userId: 1};
      case SplitMethod.selected:
        return {for (final id in _selected) id: 1};
      case SplitMethod.exact:
        return {
          for (final e in _exact.entries)
            if ((Money.parse(e.value.text, _cur) ?? 0) > 0) e.key: Money.parse(e.value.text, _cur)!,
        };
      case SplitMethod.percentage:
        return {
          for (final e in _percent.entries)
            if ((_num(e.value.text) ?? 0) > 0) e.key: _num(e.value.text)!,
        };
      case SplitMethod.shares:
        return {
          for (final e in _shares.entries)
            if ((_num(e.value.text) ?? 0) > 0) e.key: _num(e.value.text)!,
        };
    }
  }

  /// (preview shares in minor units, validation error)
  (Map<String, int>, String?) _preview() {
    final s = context.s;
    final amount = Money.parse(_amount.text, _cur);
    final values = _values();
    if (values.isEmpty) return (const {}, s.errSplitParticipants);
    final hasNegative = [
      ..._percent.values,
      ..._shares.values,
    ].any((c) => (_num(c.text) ?? 0) < 0);
    if (hasNegative) return (const {}, s.vSplitNegative);
    if (amount == null || amount <= 0) return (const {}, null);
    final minor = _toMinor(amount);
    switch (_method) {
      case SplitMethod.exact:
        final m = {for (final e in values.entries) e.key: _toMinor(e.value)};
        final sum = m.values.fold<int>(0, (a, b) => a + b);
        if (sum != minor) {
          final diff = minor - sum;
          return (
            m,
            diff > 0
                ? s.splitRemaining(Money.format(_fromMinor(diff), _cur))
                : s.splitOver(Money.format(_fromMinor(-diff), _cur)),
          );
        }
        return (m, null);
      case SplitMethod.percentage:
        final total = values.values.fold<double>(0, (a, b) => a + b);
        final shares = GroupExpenseForm.splitMinor(minor, values);
        if ((total - 100).abs() > 0.0001) return (shares, s.percentTotal(_fmt(double.parse(total.toStringAsFixed(4)))));
        return (shares, null);
      default:
        return (GroupExpenseForm.splitMinor(minor, values), null);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final s = context.s;
    final valid = _form.currentState!.validate();
    final (_, err) = _preview();
    if (!valid) return;
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final uploaded = <String>[];
    try {
      final old = widget.existing?.receiptPaths ?? const <String>[];
      for (final f in _newReceipts) {
        uploaded.add(await GroupRepository.uploadFile(_g.id, f.bytes, extension: f.extension));
      }
      final paths = [..._keptReceipts, ...uploaded];
      await GroupRepository.saveExpense(
        groupId: _g.id,
        id: widget.existing?.id,
        description: _description.text,
        amount: Money.parse(_amount.text, _cur)!,
        currency: _cur,
        paidBy: _paidBy,
        date: _date,
        categoryId: _categoryId,
        method: _method,
        notes: _notes.text,
        receiptPaths: paths,
        splits: _values(),
      );
      uploaded.clear();
      for (final o in old) {
        if (!paths.contains(o)) await GroupRepository.removeFile(o);
      }
      GroupEvents.instance.changed();
      if (!mounted) return;
      AppToast.success(context, s.groupExpenseSaved);
      Navigator.of(context).pop();
    } catch (e) {
      for (final u in uploaded) {
        await GroupRepository.removeFile(u);
      }
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _store, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final accent = p.expense;
    final (preview, splitError) = _preview();
    final categories = _store.categoriesFor(TxnType.expense);
    String name(GroupMember m) => m.userId == _g.me ? '${m.name} (${s.you})' : m.name;

    return PageScaffold(
      title: _isEdit ? s.editGroupExpense : s.addGroupExpense,
      bottom: LoadingButton(label: s.saveExpense, loading: _saving, onPressed: _save),
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  children: [
                    IconBadge(icon: Icons.groups_rounded, color: accent, size: 48, circle: true),
                    AppSpacing.gapMd,
                    Text(s.totalAmount, style: context.text.bodySmall),
                    TextFormField(
                      controller: _amount,
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: AppTypography.amount(size: 40, color: accent),
                      validator: (v) => Money.parse(v ?? '', _cur) == null ? s.vAmountInvalid : null,
                      decoration: InputDecoration(
                        hintText: '0',
                        hintStyle: AppTypography.amount(size: 40, color: p.textTertiary),
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                      ),
                    ),
                    Text('${_g.name} · ${s.currencyIs(_cur)}', style: context.text.bodySmall),
                    OperatorRow(controller: _amount),
                  ],
                ),
              ),
              AppSpacing.gapXl,
              AppTextField(
                label: s.description,
                controller: _description,
                hint: s.groupExpenseHint,
                icon: Icons.short_text_rounded,
                textCapitalization: TextCapitalization.sentences,
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return s.isRequired(s.description);
                  if (t.length > 140) return s.vTooLong(140);
                  return null;
                },
              ),
              AppSpacing.gapLg,
              SelectField<String>(
                label: s.paidBy,
                initialValue: _paidBy,
                searchable: false,
                options: [
                  for (final m in _g.activeMembers) SelectOption(value: m.userId, label: name(m), icon: Icons.person_outline),
                ],
                onChanged: (v) => setState(() => _paidBy = v),
              ),
              AppSpacing.gapLg,
              SelectField<String>(
                key: ValueKey('cat-${categories.length}'),
                label: s.category,
                hint: s.selectCategory,
                initialValue: _categoryId,
                options: [
                  for (final c in categories)
                    SelectOption(
                      value: c.id,
                      label: FinanceVisuals.categoryName(s, slug: c.slug, name: c.name),
                      icon: FinanceVisuals.categoryIcon(c.icon),
                      iconColor: c.colorSlot == null ? null : FinanceVisuals.slotColor(context, c.colorSlot),
                    ),
                ],
                onChanged: (v) => setState(() => _categoryId = v),
              ),
              AppSpacing.gapLg,
              MenuGroup(children: [
                MenuTile(
                  icon: Icons.calendar_today_outlined,
                  title: s.date,
                  subtitle: DateLabels.short(_date, s),
                  onTap: _pickDate,
                ),
              ]),
              AppSpacing.gapXl,
              Text(s.splitMethod, style: context.text.titleSmall),
              AppSpacing.gapSm,
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final m in SplitMethod.values)
                    ChoiceChip(
                      avatar: Icon(GroupVisuals.methodIcon(m), size: 18),
                      label: Text(GroupVisuals.methodName(s, m)),
                      selected: _method == m,
                      showCheckmark: false,
                      onSelected: (_) => _setMethod(m),
                      shape: StadiumBorder(side: BorderSide(color: p.border)),
                    ),
                ],
              ),
              AppSpacing.gapXs,
              Text(s.splitMethodHelp(_method.name), style: context.text.bodySmall),
              AppSpacing.gapMd,
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Column(
                  children: [
                    for (final m in _g.activeMembers) _participantRow(m, name(m), preview[m.userId]),
                  ],
                ),
              ),
              if (_method == SplitMethod.exact ||
                  _method == SplitMethod.percent ||
                  _method == SplitMethod.shares)
                OperatorRow(targetOf: () => _active),
              if (splitError != null) ...[
                AppSpacing.gapSm,
                InlineMessage.error(splitError),
              ],
              AppSpacing.gapLg,
              TextFormField(
                controller: _notes,
                maxLines: 4,
                minLines: 2,
                maxLength: 500,
                decoration: InputDecoration(hintText: s.notesHint, prefixIcon: const Icon(Icons.notes_rounded)),
              ),
              AppSpacing.gapSm,
              MultiAttachmentPicker(
                label: s.receiptAttachment,
                existingPaths: widget.existing?.receiptPaths ?? const [],
                resolveUrl: GroupRepository.fileUrl,
                onChanged: (kept, picked) {
                  _keptReceipts = kept;
                  _newReceipts = picked;
                },
              ),
              AppSpacing.gapSm,
              Text(s.groupExpenseSeparateNote, style: context.text.bodySmall),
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

  Widget _participantRow(GroupMember m, String label, int? shareMinor) {
    final p = context.palette;
    final shareText = shareMinor == null ? '—' : Money.format(_fromMinor(shareMinor), _cur);
    Widget? input;
    switch (_method) {
      case SplitMethod.exact:
        input = _field(
          _exact[m.userId]!,
          suffix: Money.symbolFor(_cur),
          onChanged: (v) => _onExactTyped(m.userId, v),
          muted: !_exactManual.contains(m.userId),
        );
      case SplitMethod.percentage:
        input = _field(_percent[m.userId]!, suffix: '%');
      case SplitMethod.shares:
        input = _field(_shares[m.userId]!, suffix: '×');
      default:
        input = null;
    }
    final included = shareMinor != null && shareMinor > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      child: Row(
        children: [
          if (_method == SplitMethod.selected)
            Checkbox(
              value: _selected.contains(m.userId),
              onChanged: (v) => setState(() => v == true ? _selected.add(m.userId) : _selected.remove(m.userId)),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: MemberAvatar(member: m, size: 32),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: context.text.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (input != null)
                  Text(shareText, style: context.text.bodySmall?.copyWith(color: included ? null : p.textTertiary)),
              ],
            ),
          ),
          if (input != null)
            SizedBox(width: 120, child: input)
          else
            Text(
              shareText,
              style: context.text.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: included ? null : p.textTertiary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController c, {
    required String suffix,
    ValueChanged<String>? onChanged,
    bool muted = false,
  }) =>
      TextField(
        controller: c,
        onChanged: onChanged,
        onTap: () => _active = c,
        style: muted ? TextStyle(color: context.palette.textSecondary) : null,
        textAlign: TextAlign.end,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          isDense: true,
          hintText: '0',
          suffixText: suffix,
          contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
        ),
      );
}
