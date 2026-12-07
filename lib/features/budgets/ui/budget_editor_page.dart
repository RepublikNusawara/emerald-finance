import 'package:flutter/material.dart';

import '../../../core/constants/locale_data.dart';
import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../../finance/data/finance_store.dart';
import '../../finance/data/models.dart';
import '../../finance/ui/finance_visuals.dart';
import '../../profile/data/profile_controller.dart';
import '../data/budget_models.dart';
import '../data/budget_repository.dart';
import 'budget_visuals.dart';

/// Create or edit a budget: name, category, amount, currency, dates, recurrence.
class BudgetEditorPage extends StatefulWidget {
  const BudgetEditorPage({super.key, this.budget, this.currency});

  final Budget? budget;
  final String? currency;

  static Future<void> open(BuildContext context, {Budget? budget, String? currency}) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => BudgetEditorPage(budget: budget, currency: currency)),
      );

  @override
  State<BudgetEditorPage> createState() => _BudgetEditorPageState();
}

class _BudgetEditorPageState extends State<BudgetEditorPage> {
  final _form = GlobalKey<FormState>();
  final _store = FinanceStore.instance;
  late final TextEditingController _name;
  late final TextEditingController _amount;
  late String _currency;
  String? _categoryId;
  late DateTime _start;
  DateTime? _end;
  late BudgetRecurrence _recurrence;
  String _autoText = '';
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.budget != null;

  @override
  void initState() {
    super.initState();
    final b = widget.budget;
    final now = DateTime.now();
    _name = TextEditingController(text: b?.name ?? '');
    _amount = TextEditingController(text: b == null ? '' : Money.toInput(b.amount, b.currency));
    _currency = b?.currency ?? widget.currency ?? ProfileController.instance.profile?.currency ?? 'IDR';
    _categoryId = b?.categoryId;
    _start = b?.startDate ?? DateTime(now.year, now.month, 1);
    _end = b?.endDate;
    _recurrence = b?.recurrence ?? BudgetRecurrence.monthly;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _name.text.isEmpty) setState(_autoName);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  /// Suggest the category name until the user types their own.
  void _autoName() {
    if (_name.text.isNotEmpty && _name.text != _autoText) return;  // user typed their own
    final s = context.s;
    var text = s.allExpenses;
    if (_categoryId != null) {
      final c = _store.categoriesFor(TxnType.expense).where((c) => c.id == _categoryId);
      if (c.isEmpty) return;
      text = FinanceVisuals.categoryName(s, slug: c.first.slug, name: c.first.name);
    }
    _autoText = text;
    _name.text = text;
  }

  Future<void> _pick({required bool start}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _start : (_end ?? _start.add(const Duration(days: 30))),
      firstDate: start ? DateTime(2000) : _start,
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _start = picked;
        if (_end != null && _end!.isBefore(picked)) _end = null;
      } else {
        _end = picked;
      }
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_recurrence == BudgetRecurrence.none && _end == null) {
      setState(() => _error = context.s.oneOffNeedsEnd);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await BudgetRepository.save(
        id: widget.budget?.id,
        name: _name.text,
        categoryId: _categoryId,
        amount: Money.parse(_amount.text, _currency)!,
        currency: _currency,
        startDate: _start,
        endDate: _end,
        recurrence: _recurrence,
      );
      if (!mounted) return;
      AppToast.success(context, context.s.budgetSaved);
      Navigator.of(context).pop();
    } catch (e) {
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
    final categories = _store.categoriesFor(TxnType.expense);

    return PageScaffold(
      title: _isEdit ? s.editBudget : s.createBudget,
      bottom: LoadingButton(label: s.save, loading: _saving, onPressed: _save),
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
                    Text(s.budgetAmount, style: context.text.bodySmall),
                    TextFormField(
                      controller: _amount,
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: AppTypography.amount(size: 40, color: context.colors.primary),
                      validator: (v) {
                        final a = Money.parse(v ?? '', _currency);
                        return a == null || a <= 0 ? s.vAmountInvalid : null;
                      },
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
                    OperatorRow(controller: _amount),
                    Text(BudgetVisuals.recurrenceName(s, _recurrence), style: context.text.bodySmall),
                  ],
                ),
              ),
              AppSpacing.gapLg,
              SelectField<String>(
                key: ValueKey('cat-${categories.length}'),
                label: s.category,
                initialValue: _categoryId ?? '',
                options: [
                  SelectOption(value: '', label: s.allExpenses, icon: Icons.account_balance_wallet_outlined),
                  for (final c in categories)
                    SelectOption(
                      value: c.id,
                      label: FinanceVisuals.categoryName(s, slug: c.slug, name: c.name),
                      icon: FinanceVisuals.categoryIcon(c.icon),
                      iconColor: c.colorSlot == null ? null : FinanceVisuals.slotColor(context, c.colorSlot),
                    ),
                ],
                onChanged: (v) => setState(() {
                  _categoryId = v.isEmpty ? null : v;
                  _autoName();
                }),
              ),
              AppSpacing.gapLg,
              AppTextField(
                label: s.budgetName,
                controller: _name,
                hint: s.budgetNameHint,
                icon: Icons.label_outline_rounded,
                textCapitalization: TextCapitalization.sentences,
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return s.isRequired(s.budgetName);
                  if (t.length > 60) return s.vTooLong(60);
                  return null;
                },
              ),
              AppSpacing.gapLg,
              SelectField<String>(
                label: s.currency,
                initialValue: _currency,
                options: [
                  for (final c in LocaleData.currencies)
                    SelectOption(value: c.code, label: '${c.code} · ${c.localName(s.code)}', leading: c.symbol),
                ],
                onChanged: (v) => setState(() => _currency = v),
              ),
              AppSpacing.gapLg,
              Text(s.recurrence, style: context.text.labelMedium),
              AppSpacing.gapSm,
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final r in BudgetRecurrence.values)
                    ChoiceChip(
                      label: Text(BudgetVisuals.recurrenceName(s, r)),
                      selected: _recurrence == r,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _recurrence = r),
                      shape: StadiumBorder(side: BorderSide(color: p.border)),
                    ),
                ],
              ),
              AppSpacing.gapXs,
              Text(s.recurrenceHelp(_recurrence.name), style: context.text.bodySmall),
              AppSpacing.gapLg,
              MenuGroup(children: [
                MenuTile(
                  icon: Icons.event_outlined,
                  title: s.startDate,
                  subtitle: DateLabels.short(_start, s),
                  onTap: () => _pick(start: true),
                ),
                MenuTile(
                  icon: Icons.event_available_outlined,
                  title: _recurrence == BudgetRecurrence.none ? s.endDate : s.endDateOptional,
                  subtitle: _end == null ? s.noEndDate : DateLabels.short(_end!, s),
                  onTap: () => _pick(start: false),
                  trailing: _end == null
                      ? null
                      : IconButton(
                          tooltip: s.remove,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(() => _end = null),
                        ),
                ),
              ]),
              AppSpacing.gapSm,
              Text(s.budgetEligibleNote, style: context.text.bodySmall),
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
