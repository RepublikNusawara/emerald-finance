import 'package:flutter/material.dart';

import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import '../finance/data/finance_events.dart';
import '../finance/data/finance_repository.dart';
import '../finance/data/finance_store.dart';
import '../finance/data/models.dart';
import '../finance/ui/finance_visuals.dart';
import 'data/subscription_repository.dart';
import 'subscriptions_page.dart';

/// New subscription = a recurring expense marked as a subscription.
class SubscriptionEditorPage extends StatefulWidget {
  const SubscriptionEditorPage({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context, rootNavigator: true)
      .push(MaterialPageRoute<void>(builder: (_) => const SubscriptionEditorPage()));

  @override
  State<SubscriptionEditorPage> createState() => _SubscriptionEditorPageState();
}

class _SubscriptionEditorPageState extends State<SubscriptionEditorPage> {
  final _form = GlobalKey<FormState>();
  final _store = FinanceStore.instance;
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  String _kind = 'streaming';
  String? _accountId;
  String? _categoryId;
  Frequency _frequency = Frequency.monthly;
  DateTime _next = DateTime.now();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final a = _store.activeAccounts;
    _accountId = a.isEmpty ? null : a.first.id;
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  String get _currency => _store.account(_accountId)?.currency ?? 'IDR';

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_accountId == null) {
      setState(() => _error = context.s.addAccountFirst);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await FinanceRepository.saveRecurring(
        type: TxnType.expense,
        accountId: _accountId!,
        currency: _currency,
        amount: Money.parse(_amount.text, _currency)!,
        frequency: _frequency,
        startDate: _next,
        categoryId: _categoryId,
        merchant: _name.text,
        notes: _notes.text,
        isSubscription: true,
        subscriptionKind: _kind,
      );
      FinanceEvents.instance.changed();
      if (!mounted) return;
      AppToast.success(context, context.s.subscriptionSaved);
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
    final today = DateTime.now();

    return PageScaffold(
      title: s.addSubscription,
      bottom: LoadingButton(label: s.save, loading: _saving, onPressed: _save),
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                label: s.serviceName,
                controller: _name,
                hint: 'Netflix, Spotify, Gym…',
                icon: Icons.storefront_outlined,
                textCapitalization: TextCapitalization.words,
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return s.isRequired(s.serviceName);
                  if (t.length > 80) return s.vTooLong(80);
                  return null;
                },
              ),
              AppSpacing.gapLg,
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final k in kSubscriptionKinds)
                    ChoiceChip(
                      avatar: Icon(SubscriptionVisuals.icon(k), size: 18),
                      label: Text(SubscriptionVisuals.kindName(s, k)),
                      selected: _kind == k,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _kind = k),
                      shape: StadiumBorder(side: BorderSide(color: p.border)),
                    ),
                ],
              ),
              AppSpacing.gapLg,
              SelectField<String>(
                key: ValueKey('acc-${_store.accounts.length}'),
                label: s.paidFrom,
                initialValue: _accountId,
                options: [
                  for (final a in _store.activeAccounts)
                    SelectOption(value: a.id, label: '${a.name} · ${a.currency}', icon: Icons.account_balance_wallet_outlined),
                ],
                onChanged: (v) => setState(() => _accountId = v),
              ),
              AppSpacing.gapLg,
              TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: AppTypography.amount(size: 22, color: p.expense),
                decoration: InputDecoration(labelText: s.amount, suffixText: _currency),
                validator: (v) => Money.parse(v ?? '', _currency) == null ? s.vAmountInvalid : null,
              ),
              OperatorRow(controller: _amount),
              AppSpacing.gapLg,
              Text(s.billingFrequency, style: context.text.labelMedium),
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
              AppSpacing.gapLg,
              MenuGroup(children: [
                MenuTile(
                  icon: Icons.event_outlined,
                  title: s.nextPayment,
                  subtitle: DateLabels.short(_next, s),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _next,
                      firstDate: DateTime(today.year, today.month, today.day),
                      lastDate: DateTime(2100),
                    );
                    if (d != null) setState(() => _next = d);
                  },
                ),
              ]),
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
                    ),
                ],
                onChanged: (v) => setState(() => _categoryId = v),
              ),
              AppSpacing.gapLg,
              TextFormField(
                controller: _notes,
                maxLength: 500,
                decoration: InputDecoration(hintText: s.notesHint, prefixIcon: const Icon(Icons.notes_rounded)),
              ),
              Text(s.subscriptionPostsNote, style: context.text.bodySmall),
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
