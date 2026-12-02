import 'package:flutter/material.dart';

import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_labels.dart';
import '../../../shared/widgets/widgets.dart';
import '../../finance/data/finance_events.dart';
import '../data/debt_models.dart';
import '../data/debt_repository.dart';
import 'debt_detail_page.dart';

/// Money moved in an account by linked debts (not income or expense).
/// Renders nothing when the account has none.
class AccountDebtMovements extends StatefulWidget {
  const AccountDebtMovements({super.key, required this.accountId});

  final String accountId;

  @override
  State<AccountDebtMovements> createState() => _AccountDebtMovementsState();
}

class _AccountDebtMovementsState extends State<AccountDebtMovements> {
  final _events = FinanceEvents.instance;
  List<DebtMovement> _items = const [];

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
      final items = await DebtRepository.movements(widget.accountId);
      if (mounted) setState(() => _items = items);
    } catch (_) {/* optional section */}
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const SizedBox.shrink();
    final s = context.s;
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSpacing.gapXl,
        SectionHeader(title: s.debtMovements),
        MenuGroup(
          children: [
            for (final m in _items)
              MenuTile(
                icon: m.amount >= 0 ? Icons.south_west_rounded : Icons.north_east_rounded,
                color: m.amount >= 0 ? p.income : p.expense,
                title: m.person,
                subtitle: '${switch (m.kind) {
                  'lent' => s.dmLent,
                  'borrowed' => s.dmBorrowed,
                  'repaid_to_me' => s.dmRepaidToMe,
                  _ => s.dmIRepaid,
                }} · ${DateLabels.short(m.date, s)}',
                trailing: Text(
                  '${m.amount >= 0 ? '+' : '−'}${Money.format(m.amount.abs(), m.currency)}',
                  style: context.text.labelLarge?.copyWith(color: m.amount >= 0 ? p.income : p.expense),
                ),
                onTap: () => DebtDetailPage.open(context, m.debtId),
              ),
          ],
        ),
        AppSpacing.gapXs,
        Text(s.debtMovementsNote, style: context.text.bodySmall),
      ],
    );
  }
}
