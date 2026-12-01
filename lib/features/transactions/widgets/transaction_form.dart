import 'package:flutter/material.dart';

import '../../../core/constants/feature_stages.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../../profile/data/profile_controller.dart';
import '../../../core/i18n/locale_controller.dart';

enum TransactionKind { income, expense }

/// Shared layout for Add Income / Add Expense.
/// UI only: inputs are interactive, saving is disabled until Stage 03.
class TransactionForm extends StatefulWidget {
  const TransactionForm({super.key, required this.kind});

  final TransactionKind kind;

  @override
  State<TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends State<TransactionForm> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = DateTime.now();

  bool get _isIncome => widget.kind == TransactionKind.income;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final accent = _isIncome ? p.income : p.expense;
    final s = context.s;

    return PageScaffold(
      title: _isIncome ? s.addIncome : s.addExpense,
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          StageBadge(
            stage: FeatureStage.transactions,
            label: s.saving,
          ),
          AppSpacing.gapMd,
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: null, // Enabled in Stage 03.
              child: Text(_isIncome ? s.saveIncome : s.saveExpense),
            ),
          ),
        ],
      ),
      children: [
        // Amount
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              IconBadge(
                icon: _isIncome
                    ? Icons.south_west_rounded
                    : Icons.north_east_rounded,
                color: accent,
                size: 48,
                circle: true,
              ),
              AppSpacing.gapMd,
              Text(s.amount, style: context.text.bodySmall),
              TextField(
                controller: _amount,
                textAlign: TextAlign.center,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: AppTypography.amount(size: 40, color: accent),
                decoration: InputDecoration(
                  hintText: '0.00',
                  hintStyle:
                      AppTypography.amount(size: 40, color: p.textTertiary),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
              Text(
                s.currencyIs(ProfileController.instance.profile?.currency ?? '—'),
                style: context.text.bodySmall,
              ),
            ],
          ),
        ),
        AppSpacing.gapXl,
        MenuGroup(
          title: s.details,
          children: [
            MenuTile(
              icon: Icons.category_outlined,
              title: s.category,
              subtitle: s.notSelected,
              trailing: const StageBadge(stage: FeatureStage.transactions, compact: true),
            ),
            MenuTile(
              icon: Icons.account_balance_wallet_outlined,
              title: _isIncome ? s.toAccount : s.fromAccount,
              subtitle: s.notSelected,
              trailing: const StageBadge(stage: FeatureStage.accounts, compact: true),
            ),
            MenuTile(
              icon: Icons.calendar_today_outlined,
              title: s.date,
              subtitle: DateLabels.short(_date),
              onTap: _pickDate,
            ),
            if (!_isIncome)
              MenuTile(
                icon: Icons.groups_outlined,
                title: s.splitWithGroup,
                subtitle: s.personalExpense,
                trailing: const StageBadge(stage: FeatureStage.groups, compact: true),
              ),
          ],
        ),
        AppSpacing.gapXl,
        TextField(
          controller: _note,
          maxLines: 3,
          minLines: 2,
          decoration: InputDecoration(
            hintText: s.addNote,
            prefixIcon: const Icon(Icons.notes_rounded),
          ),
        ),
      ],
    );
  }
}
