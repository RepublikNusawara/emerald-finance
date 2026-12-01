import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';
import '../../core/i18n/locale_controller.dart';

enum _GroupTab { expenses, balances, members }

/// Layout for a single group. Data loads by [groupId] from Stage 05.
class GroupDetailsPage extends StatefulWidget {
  const GroupDetailsPage({super.key, required this.groupId});

  final String groupId;

  @override
  State<GroupDetailsPage> createState() => _GroupDetailsPageState();
}

class _GroupDetailsPageState extends State<GroupDetailsPage> {
  _GroupTab _tab = _GroupTab.expenses;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;

    final placeholder = switch (_tab) {
      _GroupTab.expenses => PlaceholderState(
          icon: Icons.receipt_outlined,
          title: s.noSharedExpenses,
          message: s.noSharedExpensesMsg,
          stage: FeatureStage.groups,
          compact: true,
        ),
      _GroupTab.balances => PlaceholderState(
          icon: Icons.swap_horiz_rounded,
          title: s.tabBalances,
          message: s.balancesMsg,
          stage: FeatureStage.groups,
          compact: true,
        ),
      _GroupTab.members => PlaceholderState(
          icon: Icons.person_add_alt_1_outlined,
          title: s.tabMembers,
          message: s.membersMsg,
          stage: FeatureStage.groups,
          compact: true,
        ),
    };

    return PageScaffold(
      title: s.groupDetails,
      bottom: SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: null, child: Text(s.settleUp)),
      ),
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              IconBadge(
                icon: Icons.groups_rounded,
                color: context.colors.primary,
                size: 64,
                circle: true,
              ),
              AppSpacing.gapMd,
              Text(s.groupName, style: context.text.titleLarge),
              AppSpacing.gapXs,
              Text(
                s.groupId(widget.groupId),
                style: context.text.bodySmall,
              ),
              AppSpacing.gapLg,
              Row(
                children: [
                  Expanded(child: _Figure(label: s.totalSpent, p: p)),
                  Expanded(child: _Figure(label: s.yourBalance, p: p)),
                ],
              ),
            ],
          ),
        ),
        AppSpacing.gapXl,
        SegmentedButton<_GroupTab>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: _GroupTab.expenses, label: Text(s.tabExpenses)),
            ButtonSegment(value: _GroupTab.balances, label: Text(s.tabBalances)),
            ButtonSegment(value: _GroupTab.members, label: Text(s.tabMembers)),
          ],
          selected: {_tab},
          onSelectionChanged: (s) => setState(() => _tab = s.first),
        ),
        AppSpacing.gapLg,
        AppCard(child: placeholder),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.p});

  final String label;
  final AppPalette p;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: context.text.bodySmall),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          '—',
          style: context.text.titleLarge?.copyWith(color: p.textTertiary),
        ),
      ],
    );
  }
}
