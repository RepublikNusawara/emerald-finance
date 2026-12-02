import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/finance/money.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';
import '../../core/i18n/locale_controller.dart';
import 'data/group_models.dart';
import 'data/group_repository.dart';
import 'ui/group_editor_page.dart';
import 'ui/group_visuals.dart';

class GroupsPage extends StatefulWidget {
  const GroupsPage({super.key});

  @override
  State<GroupsPage> createState() => _GroupsPageState();
}

class _GroupsPageState extends State<GroupsPage> {
  final _events = GroupEvents.instance;
  List<GroupSummary>? _groups;
  List<PendingInvite> _invites = const [];
  String? _error;
  bool _loading = true;
  final Set<String> _busy = {};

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
      final r = await Future.wait([
        GroupRepository.myGroups(),
        GroupRepository.myInvitations(),
      ]);
      if (!mounted) return;
      setState(() {
        _groups = r[0] as List<GroupSummary>;
        _invites = r[1] as List<PendingInvite>;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _create() async {
    final id = await GroupEditorPage.open(context);
    if (id != null && mounted) context.push(AppRoutes.groupDetails(id));
  }

  Future<void> _join() async {
    final s = context.s;
    final ctrl = TextEditingController();
    final token = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.joinGroup),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.joinGroupMsg, style: ctx.text.bodySmall),
            AppSpacing.gapMd,
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: InputDecoration(
                hintText: s.inviteLinkHint,
                prefixIcon: const Icon(Icons.link_rounded),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, GroupRepository.tokenFrom(ctrl.text) ?? ''),
            child: Text(s.continueLabel),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (token == null || !mounted) return;
    if (token.isEmpty) {
      AppToast.error(context, s.errInviteInvalid);
      return;
    }
    context.push(AppRoutes.joinGroup(token));
  }

  Future<void> _accept(PendingInvite i) async {
    setState(() => _busy.add(i.id));
    try {
      final gid = await GroupRepository.acceptInvitation(i.token);
      GroupEvents.instance.changed();
      if (mounted) {
        AppToast.success(context, context.s.joinedGroup(i.groupName));
        context.push(AppRoutes.groupDetails(gid));
      }
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    } finally {
      if (mounted) setState(() => _busy.remove(i.id));
    }
  }

  Future<void> _decline(PendingInvite i) async {
    setState(() => _busy.add(i.id));
    try {
      await GroupRepository.declineInvitation(i.id);
      GroupEvents.instance.changed();
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    } finally {
      if (mounted) setState(() => _busy.remove(i.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    final groups = _groups ?? const <GroupSummary>[];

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
                style: context.text.titleLarge?.copyWith(color: AppColors.white),
              ),
              AppSpacing.gapXs,
              Text(
                s.splitBillsMsg,
                style: context.text.bodyMedium?.copyWith(color: AppColors.white.faded(0.75)),
              ),
              AppSpacing.gapSm,
              Text(
                s.groupsSeparateNote,
                style: context.text.bodySmall?.copyWith(color: AppColors.white.faded(0.65)),
              ),
            ],
          ),
        ),
        AppSpacing.gapLg,
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _create,
                icon: const Icon(Icons.group_add_outlined),
                label: Text(s.createGroup),
              ),
            ),
            AppSpacing.gapMd,
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _join,
                icon: const Icon(Icons.link_rounded),
                label: Text(s.joinGroup),
              ),
            ),
          ],
        ),
        if (_invites.isNotEmpty) ...[
          AppSpacing.gapXl,
          SectionHeader(title: s.pendingInvitations),
          for (final i in _invites) ...[
            AppCard(
              child: Row(
                children: [
                  GroupAvatar(type: i.type, size: 44),
                  AppSpacing.gapMd,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(i.groupName, style: context.text.titleSmall),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(s.invitedByName(i.invitedBy), style: context.text.bodySmall),
                      ],
                    ),
                  ),
                  if (_busy.contains(i.id))
                    const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  else ...[
                    IconButton(
                      tooltip: s.decline,
                      onPressed: () => _decline(i),
                      icon: Icon(Icons.close_rounded, color: p.expense),
                    ),
                    FilledButton(onPressed: () => _accept(i), child: Text(s.accept)),
                  ],
                ],
              ),
            ),
            AppSpacing.gapSm,
          ],
        ],
        AppSpacing.gapXl,
        SectionHeader(title: s.yourGroups),
        if (_loading || _error != null)
          AsyncStateView(loading: _loading, error: _error, onRetry: _load)
        else if (groups.isEmpty)
          AppCard(
            child: PlaceholderState(
              icon: Icons.groups_rounded,
              title: s.noGroups,
              message: s.noGroupsMsg,
              compact: true,
            ),
          )
        else
          for (final g in groups) ...[
            AppCard(
              onTap: () => context.push(AppRoutes.groupDetails(g.id)),
              child: Row(
                children: [
                  GroupAvatar(type: g.type, imagePath: g.imagePath),
                  AppSpacing.gapMd,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(g.name,
                            style: context.text.titleSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          '${GroupVisuals.typeName(s, g.type)} · ${s.membersCount(g.memberCount)} · ${Money.format(g.totalExpenses, g.currency, hideDecimalsWhenWhole: true)}',
                          style: context.text.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  AppSpacing.gapSm,
                  if (g.pendingForMe > 0) ...[
                    Tooltip(
                      message: context.s.paymentsToConfirm(g.pendingForMe),
                      child: Badge(
                        label: Text('${g.pendingForMe}'),
                        child: Icon(Icons.notifications_active_outlined, color: p.warning),
                      ),
                    ),
                    AppSpacing.gapSm,
                  ],
                  NetAmount(net: g.myNet, currency: g.currency),
                ],
              ),
            ),
            AppSpacing.gapSm,
          ],
      ],
    );
  }
}
