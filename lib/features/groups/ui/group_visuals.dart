import 'package:flutter/material.dart';

import '../../../core/finance/money.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/i18n/strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';

abstract final class GroupVisuals {
  static IconData typeIcon(GroupType t) => switch (t) {
        GroupType.friends => Icons.diversity_3_rounded,
        GroupType.family => Icons.family_restroom_rounded,
        GroupType.couple => Icons.favorite_rounded,
        GroupType.housemates => Icons.home_rounded,
        GroupType.travel => Icons.flight_takeoff_rounded,
        GroupType.office => Icons.work_rounded,
        GroupType.custom => Icons.groups_rounded,
      };

  static String typeName(S s, GroupType t) => switch (t) {
        GroupType.friends => s.gtFriends,
        GroupType.family => s.gtFamily,
        GroupType.couple => s.gtCouple,
        GroupType.housemates => s.gtHousemates,
        GroupType.travel => s.gtTravel,
        GroupType.office => s.gtOffice,
        GroupType.custom => s.gtCustom,
      };

  static String methodName(S s, SplitMethod m) => switch (m) {
        SplitMethod.equal => s.splitEqual,
        SplitMethod.exact => s.splitExact,
        SplitMethod.percentage => s.splitPercentage,
        SplitMethod.shares => s.splitShares,
        SplitMethod.selected => s.splitSelected,
      };

  static IconData methodIcon(SplitMethod m) => switch (m) {
        SplitMethod.equal => Icons.drag_handle_rounded,
        SplitMethod.exact => Icons.pin_outlined,
        SplitMethod.percentage => Icons.percent_rounded,
        SplitMethod.shares => Icons.pie_chart_outline_rounded,
        SplitMethod.selected => Icons.checklist_rounded,
      };

  /// Colour for a net balance: owed to me → income, I owe → expense.
  static Color netColor(BuildContext context, double net) {
    final p = context.palette;
    if (net > 0) return p.income;
    if (net < 0) return p.expense;
    return p.textSecondary;
  }

  static String netLabel(S s, double net, String currency) {
    if (net > 0) return s.youAreOwed(Money.format(net, currency));
    if (net < 0) return s.youOweAmount(Money.format(-net, currency));
    return s.settledUp;
  }
}

/// Group cover image (private bucket) or a type icon.
class GroupAvatar extends StatelessWidget {
  const GroupAvatar({
    super.key,
    required this.type,
    this.imagePath,
    this.size = 48,
  });

  final GroupType type;
  final String? imagePath;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icon = IconBadge(
      icon: GroupVisuals.typeIcon(type),
      color: context.colors.primary,
      size: size,
      circle: true,
    );
    if (imagePath == null) return icon;
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: FutureBuilder<String>(
          future: GroupRepository.fileUrl(imagePath!),
          builder: (context, snap) => snap.hasData
              ? Image.network(
                  snap.data!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => icon,
                )
              : icon,
        ),
      ),
    );
  }
}

/// Small avatar for a group member.
class MemberAvatar extends StatelessWidget {
  const MemberAvatar({super.key, required this.member, this.size = 36});

  final GroupMember member;
  final double size;

  @override
  Widget build(BuildContext context) =>
      UserAvatar(imageUrl: member.avatarUrl, initials: member.initials, size: size);
}

/// "Rp 20.000 · you owe" style amount with colour.
class NetAmount extends StatelessWidget {
  const NetAmount({super.key, required this.net, required this.currency, this.style});

  final double net;
  final String currency;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final c = GroupVisuals.netColor(context, net);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          net == 0 ? '—' : Money.format(net.abs(), currency),
          style: (style ?? context.text.titleSmall)?.copyWith(color: c, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          net > 0 ? s.owedToYou : (net < 0 ? s.youOweShort : s.settledUp),
          style: context.text.bodySmall?.copyWith(color: c),
        ),
      ],
    );
  }
}
