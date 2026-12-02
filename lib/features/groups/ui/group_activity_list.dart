import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/router/app_routes.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';
import '../group_details_page.dart';
import 'group_expense_detail_page.dart';

/// Recent shared expenses across all of the user's groups (Activity tab).
/// Kept apart from personal transactions — nothing here touches balances.
class GroupActivityList extends StatefulWidget {
  const GroupActivityList({super.key});

  @override
  State<GroupActivityList> createState() => _GroupActivityListState();
}

class _GroupActivityListState extends State<GroupActivityList> {
  final _events = GroupEvents.instance;
  List<GroupExpenseItem>? _items;
  String? _error;
  bool _loading = true;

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
      final items = await GroupRepository.activity(limit: 60);
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final items = _items;
    if (items == null) {
      return AsyncStateView(loading: _loading, error: _error, onRetry: _load);
    }
    if (items.isEmpty) {
      return AppCard(
        child: PlaceholderState(
          icon: Icons.groups_rounded,
          title: s.noSharedExpenses,
          message: s.groupActivityEmpty,
          action: FilledButton.icon(
            onPressed: () => context.go(AppRoutes.groups),
            icon: const Icon(Icons.groups_outlined),
            label: Text(s.openGroups),
          ),
        ),
      );
    }
    final me = AuthController.instance.user?.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final e in items)
                GroupExpenseTile(
                  item: e,
                  showGroup: true,
                  paidByMe: e.paidBy == me,
                  payerName: e.paidBy == me ? s.you : (e.paidByName ?? s.formerMember),
                  onTap: () => GroupExpenseDetailPage.open(context, e.id),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(s.groupActivityNote, style: context.text.bodySmall),
      ],
    );
  }
}
