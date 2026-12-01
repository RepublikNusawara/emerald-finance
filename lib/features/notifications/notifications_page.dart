import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../core/i18n/locale_controller.dart';
import '../../shared/widgets/widgets.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return PageScaffold(
      title: s.notifications,
      children: [
        AppCard(
          child: PlaceholderState(
            icon: Icons.notifications_none_rounded,
            title: s.caughtUp,
            message: s.caughtUpMsg,
            stage: FeatureStage.notifications,
          ),
        ),
      ],
    );
  }
}
