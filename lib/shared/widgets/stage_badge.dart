import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/i18n/locale_controller.dart';

/// Clearly marks a feature that is not implemented yet.
/// [stage] is a stage number from FeatureStage (e.g. '04'); rendered as
/// "Coming in Stage 04", "Saving · Stage 03" or compact "Stage 03".
class StageBadge extends StatelessWidget {
  const StageBadge({
    super.key,
    required this.stage,
    this.label,
    this.compact = false,
  });

  final String stage;
  final String? label;

  /// Shows only the stage name — for tight spots like list trailing.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    final name = stage.isEmpty ? s.comingSoon : s.stage(stage);
    final text = compact || stage.isEmpty && label == null
        ? name
        : (label == null ? s.comingIn(name) : '$label · $name');
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.sm : AppSpacing.md,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: p.warning.withAlpha(26),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: p.warning.withAlpha(70)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.hourglass_empty_rounded, size: 14, color: p.warning),
          const SizedBox(width: AppSpacing.xs),
          Text(
            text,
            maxLines: 1,
            style: context.text.labelSmall?.copyWith(color: p.warning),
          ),
        ],
      ),
    );
  }
}
