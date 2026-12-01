import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';
import '../../core/i18n/locale_controller.dart';

class GroupsPage extends StatelessWidget {
  const GroupsPage({super.key});

  /// Route id used only to preview the empty Group Details layout.
  static const String previewId = 'preview';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    return PageScaffold(
      title: s.groups,
      largeTitle: true,
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [p.heroStart, p.heroEnd],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.splitBillsTitle,
                style: context.text.titleLarge
                    ?.copyWith(color: AppColors.white),
              ),
              AppSpacing.gapXs,
              Text(
                s.splitBillsMsg,
                style: context.text.bodyMedium
                    ?.copyWith(color: AppColors.white.faded(0.75)),
              ),
              AppSpacing.gapLg,
              const StageBadge(stage: FeatureStage.groups),
            ],
          ),
        ),
        AppSpacing.gapLg,
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: null,
                icon: const Icon(Icons.group_add_outlined),
                label: Text(s.createGroup),
              ),
            ),
            AppSpacing.gapMd,
            Expanded(
              child: OutlinedButton.icon(
                onPressed: null,
                icon: const Icon(Icons.qr_code_rounded),
                label: Text(s.joinGroup),
              ),
            ),
          ],
        ),
        AppSpacing.gapXl,
        SectionHeader(title: s.yourGroups),
        AppCard(
          child: PlaceholderState(
            icon: Icons.groups_rounded,
            title: s.noGroups,
            message: s.noGroupsMsg,
            stage: FeatureStage.groups,
            compact: true,
            action: TextButton.icon(
              onPressed: () =>
                  context.push(AppRoutes.groupDetails(previewId)),
              icon: const Icon(Icons.visibility_outlined, size: 18),
              label: Text(s.previewGroupLayout),
            ),
          ),
        ),
      ],
    );
  }
}
