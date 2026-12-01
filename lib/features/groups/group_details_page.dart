import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';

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

    final placeholder = switch (_tab) {
      _GroupTab.expenses => const PlaceholderState(
          icon: Icons.receipt_outlined,
          title: 'No shared expenses',
          message: 'Bills added to this group appear here with who paid.',
          stage: FeatureStage.groups,
          compact: true,
        ),
      _GroupTab.balances => const PlaceholderState(
          icon: Icons.swap_horiz_rounded,
          title: 'Balances',
          message: 'Simplified debts between members will be calculated here.',
          stage: FeatureStage.groups,
          compact: true,
        ),
      _GroupTab.members => const PlaceholderState(
          icon: Icons.person_add_alt_1_outlined,
          title: 'Members',
          message: 'Invite people by link or email.',
          stage: FeatureStage.groups,
          compact: true,
        ),
    };

    return PageScaffold(
      title: 'Group details',
      bottom: const SizedBox(
        width: double.infinity,
        child: FilledButton(onPressed: null, child: Text('Settle up')),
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
              Text('Group name', style: context.text.titleLarge),
              AppSpacing.gapXs,
              Text(
                'ID: ${widget.groupId}',
                style: context.text.bodySmall,
              ),
              AppSpacing.gapLg,
              Row(
                children: [
                  Expanded(child: _Figure(label: 'Total spent', p: p)),
                  Expanded(child: _Figure(label: 'Your balance', p: p)),
                ],
              ),
            ],
          ),
        ),
        AppSpacing.gapXl,
        SegmentedButton<_GroupTab>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: _GroupTab.expenses, label: Text('Expenses')),
            ButtonSegment(value: _GroupTab.balances, label: Text('Balances')),
            ButtonSegment(value: _GroupTab.members, label: Text('Members')),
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
