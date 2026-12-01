import 'package:flutter/material.dart';

import '../../core/constants/feature_stages.dart';
import '../../shared/widgets/widgets.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const PageScaffold(
      title: 'Notifications',
      children: [
        AppCard(
          child: PlaceholderState(
            icon: Icons.notifications_none_rounded,
            title: "You're all caught up",
            message: 'Budget alerts, group activity and payment reminders '
                'will show up here.',
            stage: FeatureStage.notifications,
          ),
        ),
      ],
    );
  }
}
