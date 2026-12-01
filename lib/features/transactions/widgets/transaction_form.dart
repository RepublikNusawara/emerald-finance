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
import '../../finance/ui/attachment_picker.dart';
import '../../finance/ui/finance_visuals.dart';

/// Add or edit an income, expense or transfer — saved to Supabase.
/// New income/expense entries can also be saved as a recurring schedule.
class TransactionForm extends StatefulWidget {
  const TransactionForm({
    super.key,
    required this.kind,
    this.existing,
    this.startRepeating = false,
  });

  final TxnType kind;

  /// Opens with "Repeat" switched on (used from the recurring page).
  final bool startRepeating;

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
  late final TextEditingController _description;
  late final TextEditingController _merchant;
  late final TextEditingController _notes;
  late DateTime _date;
  String? _accountId;
  String? _toAccountId;
  String? _categoryId;
  PickedAttachment? _newAttachment;
  bool _removeAttachment = false;
  bool _repeat = false;
  Frequency _frequency = Frequency.monthly;
  DateTime? _endDate;
  bool _saving = false;
  bool _deleting = false;
  String? _error;

  TxnType get _kind => widget.kind;
  bool get _isEdit => widget.existing != null;
  bool get _canRepeat => !_isEdit && _kind != TxnType.transfer;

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
    _description = TextEditingController(text: e?.description ?? '');
    _merchant = TextEditingController(text: e?.merchant ?? '');
    _notes = TextEditingController(text: e?.notes ?? '');
    _repeat = widget.startRepeating && _canRepeat;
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
    _description.dispose();
    _merchant.dispose();
    _notes.dispose();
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
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _date.add(const Duration(days: 365)),
      firstDate: _date,
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _endDate = picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = context.s;
    setState(() {
      _saving = true;
      _error = null;
    });
    String? uploaded;
    try {
      final amount = Money.parse(_amount.text, _currency)!;

      if (_canRepeat && _repeat) {
        await FinanceRepository.saveRecurring(
          type: _kind,
          accountId: _accountId!,
          currency: _currency,
          amount: amount,
          frequency: _frequency,
          startDate: _date,
          endDate: _endDate,
          categoryId: _categoryId,
          description: _description.text,
          merchant: _merchant.text,
          notes: _notes.text,
        );
      } else {
        final oldPath = widget.existing?.attachmentPath;
        if (_newAttachment != null) {
          uploaded = await FinanceRepository.uploadAttachment(
            _newAttachment!.bytes,
            extension: _newAttachment!.extension,
          );
        }
        final path = uploaded ?? (_removeAttachment ? null : oldPath);
        await FinanceRepository.saveTransaction(
          id: widget.existing?.id,
          type: _kind,
          accountId: _accountId!,
          currency: _currency,
          amount: amount,
          date: _date,
          categoryId: _categoryId,
          description: _description.text,
          merchant: _merchant.text,
          notes: _notes.text,
          attachmentPath: path,
          toAccountId: _toAccountId,
          toCurrency: _toAccount?.currency,
          transferAmount: _crossCurrency
              ? Money.parse(_received.text, _toAccount!.currency)
              : null,
        );
        uploaded = null; // saved — keep the file
        if (oldPath != null && oldPath != path) {
          await FinanceRepository.removeAttachment(oldPath);
        }
      }
      FinanceEvents.instance.changed();
      if (!mounted) return;
      AppToast.success(
          context, _repeat && _canRepeat ? s.recurringSaved : s.transactionSaved);
      Navigator.of(context).pop();
    } catch (e) {
      if (uploaded != null) await FinanceRepository.removeAttachment(uploaded);
      if (mounted) setState(() => _error = '$e');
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
      await FinanceRepository.deleteTransaction(widget.existing!);
      FinanceEvents.instance.changed();
      if (!mounted) return;
      AppToast.success(context, s.transactionDeleted);
      Navigator.of(context).pop(true);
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
    final repeating = _canRepeat && _repeat;

    return PageScaffold(
      title: _title(s),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LoadingButton(
            label: repeating ? s.saveRecurring : _saveLabel(s),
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

              if (_kind != TxnType.transfer) ...[
                SelectField<String>(
                  key: ValueKey('cat-${categories.length}'),
                  label: _kind == TxnType.income
                      ? s.incomeCategory
                      : s.expenseCategory,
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
                AppSpacing.gapLg,
              ],

              SelectField<String>(
                key: ValueKey('from-${_store.accounts.length}'),
                label: switch (_kind) {
                  TxnType.income => s.receivingAccount,
                  TxnType.expense => s.paymentAccount,
                  TxnType.transfer => s.fromAccount,
                },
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

              if (_kind == TxnType.expense) ...[
                AppSpacing.gapLg,
                AppTextField(
                  label: s.merchant,
                  controller: _merchant,
                  hint: s.merchantHint,
                  icon: Icons.storefront_outlined,
                  textCapitalization: TextCapitalization.words,
                  validator: (v) =>
                      (v ?? '').trim().length > 80 ? s.vTooLong(80) : null,
                ),
              ],

              AppSpacing.gapLg,
              AppTextField(
                label: s.description,
                controller: _description,
                hint: s.descriptionHint,
                icon: Icons.short_text_rounded,
                textCapitalization: TextCapitalization.sentences,
                validator: (v) =>
                    (v ?? '').trim().length > 140 ? s.vTooLong(140) : null,
              ),

              AppSpacing.gapLg,
              MenuGroup(
                children: [
                  MenuTile(
                    icon: Icons.calendar_today_outlined,
                    title: repeating ? s.firstDate : s.date,
                    subtitle: DateLabels.short(_date, s),
                    onTap: _pickDate,
                  ),
                  if (_canRepeat)
                    MenuTile(
                      icon: Icons.event_repeat_rounded,
                      title: s.repeat,
                      subtitle: _repeat
                          ? s.frequencyName(_frequency.name)
                          : s.doesNotRepeat,
                      trailing: Switch(
                        value: _repeat,
                        onChanged: (v) => setState(() => _repeat = v),
                      ),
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

              if (repeating) ...[
                AppSpacing.gapLg,
                Text(s.frequency, style: context.text.labelMedium),
                AppSpacing.gapSm,
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final f in Frequency.values)
                      ChoiceChip(
                        label: Text(s.frequencyName(f.name)),
                        selected: _frequency == f,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _frequency = f),
                        shape: StadiumBorder(side: BorderSide(color: p.border)),
                      ),
                  ],
                ),
                AppSpacing.gapMd,
                MenuGroup(
                  children: [
                    MenuTile(
                      icon: Icons.event_busy_outlined,
                      title: s.endDate,
                      subtitle: _endDate == null
                          ? s.noEndDate
                          : DateLabels.short(_endDate!, s),
                      onTap: _pickEndDate,
                      trailing: _endDate == null
                          ? null
                          : IconButton(
                              tooltip: s.remove,
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => setState(() => _endDate = null),
                            ),
                    ),
                  ],
                ),
                AppSpacing.gapSm,
                InlineMessage.info(s.recurringAutoNote),
              ],

              AppSpacing.gapLg,
              TextFormField(
                controller: _notes,
                maxLines: 4,
                minLines: 2,
                maxLength: 500,
                decoration: InputDecoration(
                  hintText: s.notesHint,
                  prefixIcon: const Icon(Icons.notes_rounded),
                ),
              ),

              if (!repeating) ...[
                AppSpacing.gapSm,
                AttachmentPicker(
                  label: _kind == TxnType.expense
                      ? s.receiptAttachment
                      : s.attachment,
                  existingPath: widget.existing?.attachmentPath,
                  onChanged: (picked, removed) {
                    _newAttachment = picked;
                    _removeAttachment = removed;
                  },
                ),
              ],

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
