import 'package:flutter/material.dart';

import '../../../core/constants/feature_stages.dart';
import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/i18n/strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../../accounts/account_editor_sheet.dart';
import '../../finance/data/finance_events.dart';
import '../../finance/data/finance_repository.dart';
import '../../finance/data/finance_store.dart';
import '../../finance/data/models.dart';
import '../../finance/ui/finance_visuals.dart';

/// Add or edit an income, expense or transfer — saved to Supabase.
class TransactionForm extends StatefulWidget {
  const TransactionForm({super.key, required this.kind, this.existing});

  final TxnType kind;

  /// When set, the form edits this transaction.
  final Txn? existing;

  static Future<void> openEditor(BuildContext context, Txn txn) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => TransactionForm(kind: txn.type, existing: txn),
        ),
      );

  @override
  State<TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends State<TransactionForm> {
  final _form = GlobalKey<FormState>();
  final _store = FinanceStore.instance;
  late final TextEditingController _amount;
  late final TextEditingController _received;
  late final TextEditingController _note;
  late DateTime _date;
  String? _accountId;
  String? _toAccountId;
  String? _categoryId;
  bool _saving = false;
  bool _deleting = false;
  String? _error;

  TxnType get _kind => widget.kind;
  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _date = e?.date ?? DateTime.now();
    _accountId = e?.account?.id ?? _defaultAccountId();
    _toAccountId = e?.toAccount?.id;
    _categoryId = e?.category?.id;
    _amount = TextEditingController(
        text: e == null ? '' : Money.toInput(e.amount, e.currency));
    _received = TextEditingController(
      text: e?.transferAmount == null || e?.toAccount == null
          ? ''
          : Money.toInput(e!.transferAmount!, e.toAccount!.currency),
    );
    _note = TextEditingController(text: e?.description ?? '');
    _store.addListener(_onStore);
  }

  String? _defaultAccountId() {
    final active = _store.activeAccounts;
    return active.length == 1 ? active.first.id : null;
  }

  void _onStore() {
    if (!mounted) return;
    setState(() => _accountId ??= _defaultAccountId());
  }

  @override
  void dispose() {
    _store.removeListener(_onStore);
    _amount.dispose();
    _received.dispose();
    _note.dispose();
    super.dispose();
  }

  Account? get _account => _store.account(_accountId);
  Account? get _toAccount => _store.account(_toAccountId);
  String get _currency =>
      _account?.currency ?? widget.existing?.currency ?? 'USD';
  bool get _crossCurrency =>
      _kind == TxnType.transfer &&
      _account != null &&
      _toAccount != null &&
      _account!.currency != _toAccount!.currency;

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
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await FinanceRepository.saveTransaction(
        id: widget.existing?.id,
        type: _kind,
        accountId: _accountId!,
        amount: Money.parse(_amount.text, _currency)!,
        date: _date,
        categoryId: _categoryId,
        description: _note.text,
        toAccountId: _toAccountId,
        transferAmount: _crossCurrency
            ? Money.parse(_received.text, _toAccount!.currency)
            : null,
      );
      FinanceEvents.instance.changed();
      if (!mounted) return;
      AppToast.success(context, context.s.transactionSaved);
      Navigator.of(context).pop();
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final s = context.s;
    final ok = await confirmDialog(
      context,
      title: s.deleteTransactionQ,
      message: s.deleteTransactionMsg,
      confirmLabel: s.delete,
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _deleting = true);
    try {
      await FinanceRepository.deleteTransaction(widget.existing!.id);
      FinanceEvents.instance.changed();
      if (!mounted) return;
      AppToast.success(context, s.transactionDeleted);
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _deleting = false);
        AppToast.error(context, '$e');
      }
    }
  }

  String _title(S s) => switch (_kind) {
        TxnType.income => _isEdit ? s.editIncome : s.addIncome,
        TxnType.expense => _isEdit ? s.editExpense : s.addExpense,
        TxnType.transfer => _isEdit ? s.editTransfer : s.addTransfer,
      };

  String _saveLabel(S s) => switch (_kind) {
        TxnType.income => s.saveIncome,
        TxnType.expense => s.saveExpense,
        TxnType.transfer => s.saveTransfer,
      };

  List<SelectOption<String>> _accountOptions(S s, {String? exclude}) => [
        for (final a in _store.activeAccounts)
          if (a.id != exclude)
            SelectOption(
              value: a.id,
              label: a.name,
              subtitle:
                  '${FinanceVisuals.accountTypeName(s, a.type)} · ${Money.format(a.balance, a.currency)}',
              icon: FinanceVisuals.accountIcon(a.type),
            ),
      ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) => _buildForm(context),
    );
  }

  Widget _buildForm(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    final accent = FinanceVisuals.typeColor(context, _kind);
    final hasAccounts = _store.activeAccounts.isNotEmpty;

    if (_store.isLoaded && !hasAccounts) {
      return PageScaffold(
        title: _title(s),
        children: [
          AppCard(
            child: PlaceholderState(
              icon: Icons.account_balance_wallet_outlined,
              title: s.needAccountFirst,
              message: s.needAccountFirstMsg,
              action: FilledButton.icon(
                onPressed: () => AccountEditorSheet.show(context),
                icon: const Icon(Icons.add_rounded),
                label: Text(s.addAccount),
              ),
            ),
          ),
        ],
      );
    }

    final categories = _kind == TxnType.transfer
        ? const <TxnCategory>[]
        : _store.categoriesFor(_kind);

    return PageScaffold(
      title: _title(s),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LoadingButton(
            label: _saveLabel(s),
            loading: _saving,
            onPressed: _deleting ? null : _save,
          ),
          if (_isEdit)
            TextButton.icon(
              onPressed: _saving || _deleting ? null : _delete,
              style: TextButton.styleFrom(foregroundColor: p.expense),
              icon: const Icon(Icons.delete_outline_rounded),
              label: Text(s.deleteTransaction),
            ),
        ],
      ),
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Amount
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  children: [
                    IconBadge(
                      icon: FinanceVisuals.typeIcon(_kind),
                      color: accent,
                      size: 48,
                      circle: true,
                    ),
                    AppSpacing.gapMd,
                    Text(
                      _kind == TxnType.transfer ? s.amountSent : s.amount,
                      style: context.text.bodySmall,
                    ),
                    TextFormField(
                      controller: _amount,
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      style: AppTypography.amount(size: 40, color: accent),
                      validator: (v) => Money.parse(v ?? '', _currency) == null
                          ? s.vAmountInvalid
                          : null,
                      decoration: InputDecoration(
                        hintText: '0',
                        hintStyle: AppTypography.amount(
                            size: 40, color: p.textTertiary),
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                      ),
                    ),
                    Text(
                      _account == null
                          ? s.selectAccountForCurrency
                          : s.currencyIs(_currency),
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              AppSpacing.gapXl,

              SelectField<String>(
                key: ValueKey('from-${_store.accounts.length}'),
                label: _kind == TxnType.income ? s.toAccount : s.fromAccount,
                hint: s.selectAccount,
                initialValue: _accountId,
                searchable: false,
                options: _accountOptions(s),
                onChanged: (v) => setState(() {
                  _accountId = v;
                  if (_toAccountId == v) _toAccountId = null;
                }),
                validator: (v) => v == null ? s.selectAccount : null,
              ),

              if (_kind == TxnType.transfer) ...[
                AppSpacing.gapLg,
                SelectField<String>(
                  key: ValueKey('to-$_accountId-${_store.accounts.length}'),
                  label: s.toAccount,
                  hint: s.selectAccount,
                  initialValue: _toAccountId,
                  searchable: false,
                  options: _accountOptions(s, exclude: _accountId),
                  onChanged: (v) => setState(() => _toAccountId = v),
                  validator: (v) => v == null ? s.selectAccount : null,
                ),
                if (_store.activeAccounts.length < 2) ...[
                  AppSpacing.gapSm,
                  InlineMessage.info(s.transferNeedsTwo),
                ],
                if (_crossCurrency) ...[
                  AppSpacing.gapLg,
                  AppTextField(
                    label: s.amountReceived(_toAccount!.currency),
                    controller: _received,
                    icon: Icons.currency_exchange_rounded,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) =>
                        Money.parse(v ?? '', _toAccount!.currency) == null
                            ? s.vAmountInvalid
                            : null,
                  ),
                  AppSpacing.gapXs,
                  Text(s.crossCurrencyNote, style: context.text.bodySmall),
                ],
                AppSpacing.gapSm,
                Text(s.transferNotIncomeNote, style: context.text.bodySmall),
              ],

              if (_kind != TxnType.transfer) ...[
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
                        label: FinanceVisuals.categoryName(s,
                            slug: c.slug, name: c.name),
                        icon: FinanceVisuals.categoryIcon(c.icon),
                        iconColor: c.colorSlot == null
                            ? null
                            : FinanceVisuals.slotColor(context, c.colorSlot),
                      ),
                  ],
                  onChanged: (v) => setState(() => _categoryId = v),
                  validator: (v) => v == null ? s.selectCategory : null,
                ),
              ],

              AppSpacing.gapLg,
              MenuGroup(
                children: [
                  MenuTile(
                    icon: Icons.calendar_today_outlined,
                    title: s.date,
                    subtitle: DateLabels.short(_date, s),
                    onTap: _pickDate,
                  ),
                  if (_kind == TxnType.expense && !_isEdit)
                    MenuTile(
                      icon: Icons.groups_outlined,
                      title: s.splitWithGroup,
                      subtitle: s.personalExpense,
                      trailing: const StageBadge(
                          stage: FeatureStage.groups, compact: true),
                    ),
                ],
              ),
              AppSpacing.gapLg,
              TextFormField(
                controller: _note,
                maxLines: 3,
                minLines: 2,
                maxLength: 140,
                decoration: InputDecoration(
                  hintText: s.addNote,
                  prefixIcon: const Icon(Icons.notes_rounded),
                ),
              ),
              if (_error != null) ...[
                AppSpacing.gapSm,
                InlineMessage.error(_error!),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
