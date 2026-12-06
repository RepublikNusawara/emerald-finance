import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import '../finance/ui/finance_visuals.dart';
import 'data/group_models.dart';
import 'data/group_repository.dart';
import 'ui/group_editor_page.dart';
import 'ui/group_expense_detail_page.dart';
import 'ui/group_expense_form.dart';
import 'ui/group_visuals.dart';
import 'ui/invite_sheet.dart';
import 'ui/settlement_view.dart';

enum _GroupTab { expenses, settle, members }

/// Group dashboard: totals, members, balances, recent expenses and debts.
class GroupDetailsPage extends StatefulWidget {
  const GroupDetailsPage({super.key, required this.groupId});

  final String groupId;

  @override
  State<GroupDetailsPage> createState() => _GroupDetailsPageState();
}

class _GroupDetailsPageState extends State<GroupDetailsPage> {
  _GroupTab _tab = _GroupTab.expenses;
  final _events = GroupEvents.instance;
  GroupOverview? _g;
  bool _loading = true;
  String? _error;
  String? _busy;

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
      final g = await GroupRepository.overview(widget.groupId);
      if (mounted) {
        setState(() {
          _g = g;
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

  Future<bool> _run(String key, Future<void> Function() action, {String? success}) async {
    setState(() => _busy = key);
    try {
      await action();
      GroupEvents.instance.changed();
      if (mounted && success != null) AppToast.success(context, success);
      return true;
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
      return false;
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _addExpense() async {
    final g = _g;
    if (g == null) return;
    await GroupExpenseForm.open(context, group: g);
  }

  Future<void> _menu(String action) async {
    final g = _g!;
    final s = context.s;
    switch (action) {
      case 'edit':
        await GroupEditorPage.open(context, group: g);
      case 'invite':
        await InviteSheet.show(context, groupId: g.id, groupName: g.name);
      case 'leave':
        final ok = await confirmDialog(
          context,
          title: s.leaveGroupQ,
          message: g.accountMemberCount <= 1 ? s.leaveLastMemberMsg : s.leaveGroupMsg,
          confirmLabel: s.leaveGroup,
          destructive: true,
        );
        if (!ok || !mounted) return;
        final left = await _run('leave', () => GroupRepository.leaveGroup(g.id));
        if (left && mounted) {
          AppToast.success(context, s.leftGroup);
          context.go(AppRoutes.groups);
        }
      case 'delete':
        final ok = await confirmDialog(
          context,
          title: s.deleteGroupQ,
          message: s.deleteGroupMsg,
          confirmLabel: s.delete,
          destructive: true,
        );
        if (!ok || !mounted) return;
        final deleted = await _run('delete', () => GroupRepository.deleteGroup(g.id));
        if (deleted && mounted) {
          AppToast.success(context, s.groupDeleted);
          context.go(AppRoutes.groups);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final g = _g;

    if (g == null) {
      return PageScaffold(
        title: s.groupDetails,
        children: [AsyncStateView(loading: _loading, error: _error ?? s.couldNotLoad, onRetry: _load)],
      );
    }

    return PageScaffold(
      title: g.name,
      actions: [
        IconButton(
          tooltip: s.inviteMembers,
          onPressed: () => _menu('invite'),
          icon: const Icon(Icons.person_add_alt_1_outlined),
        ),
        PopupMenuButton<String>(
          onSelected: _menu,
          itemBuilder: (_) => [
            if (g.isOwner) PopupMenuItem(value: 'edit', child: Text(s.editGroup)),
            PopupMenuItem(value: 'leave', child: Text(s.leaveGroup)),
            if (g.isOwner) PopupMenuItem(value: 'delete', child: Text(s.deleteGroup)),
          ],
        ),
      ],
      bottom: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: _addExpense,
          icon: const Icon(Icons.add_rounded),
          label: Text(s.addGroupExpense),
        ),
      ),
      children: [
        _Header(g: g),
        AppSpacing.gapXl,
        SegmentedButton<_GroupTab>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: _GroupTab.expenses, label: Text(s.tabExpenses)),
            ButtonSegment(value: _GroupTab.settle, label: Text(s.tabSettle)),
            ButtonSegment(value: _GroupTab.members, label: Text(s.tabMembers)),
          ],
          selected: {_tab},
          onSelectionChanged: (v) => setState(() => _tab = v.first),
        ),
        AppSpacing.gapLg,
        ...switch (_tab) {
          _GroupTab.expenses => _expenses(g),
          _GroupTab.settle => [SettlementView(group: g)],
          _GroupTab.members => _members(g),
        },
      ],
    );
  }

  List<Widget> _expenses(GroupOverview g) {
    final s = context.s;
    if (g.recent.isEmpty) {
      return [
        AppCard(
          child: PlaceholderState(
            icon: Icons.receipt_outlined,
            title: s.noSharedExpenses,
            message: s.noSharedExpensesMsg,
            compact: true,
          ),
        ),
      ];
    }
    return [
      AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final e in g.recent)
              GroupExpenseTile(
                item: e,
                payerName: e.paidBy == g.me ? s.you : g.nameOf(e.paidBy, fallback: s.formerMember),
                paidByMe: e.paidBy == g.me,
                onTap: () => GroupExpenseDetailPage.open(context, e.id),
              ),
          ],
        ),
      ),
      if (g.expenseCount > g.recent.length) ...[
        AppSpacing.gapSm,
        Text(s.showingLatest(g.recent.length), style: context.text.bodySmall, textAlign: TextAlign.center),
      ],
    ];
  }

  /// Small dialog for a guest's name. Returns the trimmed name or null.
  Future<String?> _nameDialog({required String title, String? initial, String? note}) async {
    final s = context.s;
    final ctrl = TextEditingController(text: initial ?? '');
    final key = GlobalKey<FormState>();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) {
        void submit() {
          if (key.currentState!.validate()) Navigator.of(ctx).pop(ctrl.text.trim());
        }

        return AlertDialog(
          title: Text(title),
          content: Form(
            key: key,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: ctrl,
                  autofocus: true,
                  maxLength: 60,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: s.guestNameLabel,
                    prefixIcon: const Icon(Icons.person_outline),
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty ? s.errGuestName : null,
                  onFieldSubmitted: (_) => submit(),
                ),
                if (note != null) Text(note, style: ctx.text.bodySmall),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(s.cancel)),
            TextButton(onPressed: submit, child: Text(s.save)),
          ],
        );
      },
    );
    // The controller is left to the GC: the dialog may still be animating out.
    return result;
  }

  Future<void> _addGuest(GroupOverview g) async {
    final s = context.s;
    final name = await _nameDialog(title: s.addGuestTitle, note: s.addGuestNote);
    if (name == null || !mounted) return;
    await _run('add-guest', () => GroupRepository.addGuest(g.id, name), success: s.guestAdded(name));
  }

  Future<void> _guestAction(GroupOverview g, GroupMember m, String action) async {
    final s = context.s;
    switch (action) {
      case 'rename':
        final name = await _nameDialog(title: s.renameGuest, initial: m.name);
        if (name == null || name == m.name || !mounted) return;
        await _run('rm-${m.userId}', () => GroupRepository.renameGuest(g.id, m.userId, name), success: s.guestRenamed);
      case 'claim':
        await _run('rm-${m.userId}', () async {
          final link = await GroupRepository.guestClaimLink(g.id, m.userId);
          await Clipboard.setData(ClipboardData(text: link));
        }, success: s.guestClaimNote(m.name));
      case 'remove':
        final ok = await confirmDialog(
          context,
          title: s.removeMemberQ(m.name),
          message: s.removeGuestMsg,
          confirmLabel: s.remove,
          destructive: true,
        );
        if (!ok || !mounted) return;
        await _run('rm-${m.userId}', () => GroupRepository.removeMember(g.id, m.userId), success: s.memberRemoved);
    }
  }

  List<Widget> _members(GroupOverview g) {
    final s = context.s;
    final p = context.palette;
    const spinner = SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2));
    return [
      AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final m in g.activeMembers)
              ListTile(
                leading: MemberAvatar(member: m),
                title: Text(m.userId == g.me ? '${m.name} (${s.you})' : m.name),
                subtitle: Text(m.isOwner ? s.roleOwner : (m.isGuest ? s.roleGuest : s.roleMember)),
                trailing: _busy == 'rm-${m.userId}'
                    ? spinner
                    : m.isGuest
                        ? PopupMenuButton<String>(
                            onSelected: (a) => _guestAction(g, m, a),
                            itemBuilder: (_) => [
                              PopupMenuItem(value: 'rename', child: Text(s.renameGuest)),
                              PopupMenuItem(value: 'claim', child: Text(s.copyClaimLink)),
                              PopupMenuItem(value: 'remove', child: Text(s.removeMember)),
                            ],
                          )
                        : g.isOwner && m.userId != g.me
                            ? IconButton(
                                tooltip: s.removeMember,
                                icon: Icon(Icons.person_remove_outlined, color: p.expense),
                                onPressed: () async {
                                  final ok = await confirmDialog(
                                    context,
                                    title: s.removeMemberQ(m.name),
                                    message: s.removeMemberMsg,
                                    confirmLabel: s.remove,
                                    destructive: true,
                                  );
                                  if (!ok || !mounted) return;
                                  await _run('rm-${m.userId}', () => GroupRepository.removeMember(g.id, m.userId),
                                      success: s.memberRemoved);
                                },
                              )
                            : null,
              ),
          ],
        ),
      ),
      AppSpacing.gapLg,
      FilledButton.tonalIcon(
        onPressed: _busy == 'add-guest' ? null : () => _addGuest(g),
        icon: _busy == 'add-guest' ? spinner : const Icon(Icons.person_add_rounded),
        label: Text(s.addGuest),
      ),
      AppSpacing.gapSm,
      OutlinedButton.icon(
        onPressed: () => _menu('invite'),
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: Text(s.inviteMembers),
      ),
      if (g.invitations.isNotEmpty) ...[
        AppSpacing.gapXl,
        SectionHeader(title: s.pendingInvitations),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final i in g.invitations)
                ListTile(
                  leading: Icon(i.email == null ? Icons.link_rounded : Icons.mail_outline_rounded),
                  title: Text(i.email ?? s.inviteLinkLabel),
                  subtitle: Text(s.waitingToJoin),
                  trailing: IconButton(
                    tooltip: s.revoke,
                    icon: Icon(Icons.close_rounded, color: p.expense),
                    onPressed: () => _run('inv-${i.id}', () => GroupRepository.revokeInvitation(i.id)),
                  ),
                ),
            ],
          ),
        ),
      ],
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.g});

  final GroupOverview g;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          GroupAvatar(type: g.type, imagePath: g.imagePath, size: 64),
          AppSpacing.gapMd,
          Text(g.name, style: context.text.titleLarge, textAlign: TextAlign.center),
          AppSpacing.gapXs,
          Text(
            '${GroupVisuals.typeName(s, g.type)} · ${g.currency}',
            style: context.text.bodySmall,
          ),
          if (g.description != null) ...[
            AppSpacing.gapXs,
            Text(g.description!, style: context.text.bodyMedium, textAlign: TextAlign.center),
          ],
          AppSpacing.gapLg,
          Row(
            children: [
              Expanded(
                child: _Figure(
                  label: s.totalSpent,
                  value: Money.format(g.totalExpenses, g.currency, hideDecimalsWhenWhole: true),
                ),
              ),
              Expanded(child: _Figure(label: s.tabMembers, value: '${g.memberCount}')),
              Expanded(
                child: _Figure(
                  label: s.yourBalance,
                  value: g.myNet == 0 ? s.settledUp : Money.format(g.myNet.abs(), g.currency, hideDecimalsWhenWhole: true),
                  color: GroupVisuals.netColor(context, g.myNet),
                  caption: g.myNet > 0 ? s.owedToYou : (g.myNet < 0 ? s.youOweShort : null),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, this.color, this.caption});

  final String label;
  final String value;
  final Color? color;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: context.text.bodySmall),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          value,
          style: context.text.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w700),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (caption != null) Text(caption!, style: context.text.bodySmall?.copyWith(color: color)),
      ],
    );
  }
}

/// One shared expense row (used in the group page and in Activity).
class GroupExpenseTile extends StatelessWidget {
  const GroupExpenseTile({
    super.key,
    required this.item,
    required this.payerName,
    this.onTap,
    this.showGroup = false,
    this.paidByMe = false,
  });

  final bool paidByMe;
  final GroupExpenseItem item;
  final String payerName;
  final VoidCallback? onTap;
  final bool showGroup;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final share = item.myShare;
    final String status;
    final Color statusColor;
    if (paidByMe) {
      final lent = item.amount - (share ?? 0);
      status = lent > 0 ? s.youLent(Money.format(lent, item.currency)) : s.youPaid;
      statusColor = lent > 0 ? p.income : p.textSecondary;
    } else if (share == null) {
      status = s.notInvolved;
      statusColor = p.textTertiary;
    } else {
      status = s.yourShare(Money.format(share, item.currency));
      statusColor = p.expense;
    }
    return ListTile(
      onTap: onTap,
      leading: IconBadge(
        icon: FinanceVisuals.categoryIcon(item.categoryIcon),
        color: context.colors.primary,
      ),
      title: Text(item.description, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          if (showGroup && item.groupName != null) item.groupName!,
          s.paidByName(payerName),
          DateLabels.short(item.date, s),
        ].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(Money.format(item.amount, item.currency, hideDecimalsWhenWhole: true),
              style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          Text(status, style: context.text.bodySmall?.copyWith(color: statusColor)),
        ],
      ),
    );
  }
}
