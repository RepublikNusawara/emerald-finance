import 'package:flutter/material.dart';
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

enum _GroupTab { expenses, balances, members }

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

  Future<void> _settle(GroupDebt d) async {
    final g = _g!;
    final s = context.s;
    final other = d.from == g.me ? d.to : d.from;
    final otherName = g.nameOf(other, fallback: s.member);
    final iOwe = d.from == g.me;
    final ok = await confirmDialog(
      context,
      title: s.settleUpQ,
      message: iOwe
          ? s.settleIOweMsg(otherName, Money.format(d.amount, g.currency))
          : s.settleTheyOweMsg(otherName, Money.format(d.amount, g.currency)),
      confirmLabel: s.markAsPaid,
    );
    if (!ok || !mounted) return;
    await _run('settle-$other', () => GroupRepository.settleUp(g.id, other), success: s.settledWith(otherName));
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
          message: g.memberCount == 1 ? s.leaveLastMemberMsg : s.leaveGroupMsg,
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
            ButtonSegment(value: _GroupTab.balances, label: Text(s.tabBalances)),
            ButtonSegment(value: _GroupTab.members, label: Text(s.tabMembers)),
          ],
          selected: {_tab},
          onSelectionChanged: (v) => setState(() => _tab = v.first),
        ),
        AppSpacing.gapLg,
        ...switch (_tab) {
          _GroupTab.expenses => _expenses(g),
          _GroupTab.balances => _balances(g),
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

  List<Widget> _balances(GroupOverview g) {
    final s = context.s;
    final p = context.palette;
    String name(String id) => id == g.me ? s.you : g.nameOf(id, fallback: s.formerMember);
    return [
      SectionHeader(title: s.outstandingDebts),
      if (g.debts.isEmpty)
        AppCard(
          child: PlaceholderState(
            icon: Icons.verified_outlined,
            title: s.allSettled,
            message: s.allSettledMsg,
            compact: true,
          ),
        )
      else
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final d in g.debts)
                ListTile(
                  leading: Icon(Icons.arrow_forward_rounded,
                      color: d.from == g.me ? p.expense : (d.to == g.me ? p.income : p.textSecondary)),
                  title: Text(s.owesTo(name(d.from), name(d.to))),
                  subtitle: Text(Money.format(d.amount, g.currency),
                      style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  trailing: (d.from == g.me || d.to == g.me)
                      ? (_busy == 'settle-${d.from == g.me ? d.to : d.from}'
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : FilledButton.tonal(onPressed: () => _settle(d), child: Text(s.settleUp)))
                      : null,
                ),
            ],
          ),
        ),
      AppSpacing.gapXl,
      SectionHeader(title: s.memberBalances),
      AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final m in g.members)
              ListTile(
                leading: MemberAvatar(member: m),
                title: Text(m.userId == g.me ? '${m.name} (${s.you})' : m.name),
                trailing: NetAmount(net: m.net, currency: g.currency),
              ),
          ],
        ),
      ),
      AppSpacing.gapSm,
      Text(s.balancesExplain, style: context.text.bodySmall),
    ];
  }

  List<Widget> _members(GroupOverview g) {
    final s = context.s;
    final p = context.palette;
    return [
      AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final m in g.members)
              ListTile(
                leading: MemberAvatar(member: m),
                title: Text(m.userId == g.me ? '${m.name} (${s.you})' : m.name),
                subtitle: Text(m.isOwner ? s.roleOwner : s.roleMember),
                trailing: g.isOwner && m.userId != g.me
                    ? (_busy == 'rm-${m.userId}'
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : IconButton(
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
                          ))
                    : null,
              ),
          ],
        ),
      ),
      AppSpacing.gapLg,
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
      if (item.openCount > 0 && lent > 0) {
        status = s.youLent(Money.format(lent, item.currency));
        statusColor = p.income;
      } else {
        status = s.youPaid;
        statusColor = p.textSecondary;
      }
    } else if (share == null) {
      status = s.notInvolved;
      statusColor = p.textTertiary;
    } else if (item.mySettled == true) {
      status = s.yourShare(Money.format(share, item.currency));
      statusColor = p.textSecondary;
    } else {
      status = s.youOweAmount(Money.format(share, item.currency));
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
