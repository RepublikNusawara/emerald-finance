import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/i18n/locale_controller.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/group_repository.dart';

/// Invite by email (shows up in the invitee's app) or by a shareable link.
class InviteSheet extends StatefulWidget {
  const InviteSheet({super.key, required this.groupId, required this.groupName});

  final String groupId;
  final String groupName;

  static Future<void> show(BuildContext context, {required String groupId, required String groupName}) =>
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => InviteSheet(groupId: groupId, groupName: groupName),
      );

  @override
  State<InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<InviteSheet> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _sending = false;
  bool _linking = false;
  String? _link;
  String? _sentTo;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _copy(String link) async {
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) AppToast.success(context, context.s.linkCopied);
  }

  Future<void> _invite() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _sending = true);
    try {
      final inv = await GroupRepository.createInvitation(widget.groupId, email: _email.text.trim());
      GroupEvents.instance.changed();
      if (!mounted) return;
      setState(() {
        _sentTo = inv.email;
        _link = GroupRepository.inviteLink(inv.token);
        _email.clear();
      });
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _makeLink() async {
    setState(() => _linking = true);
    try {
      final inv = await GroupRepository.createInvitation(widget.groupId);
      GroupEvents.instance.changed();
      final link = GroupRepository.inviteLink(inv.token);
      if (!mounted) return;
      setState(() {
        _link = link;
        _sentTo = null;
      });
      await _copy(link);
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    } finally {
      if (mounted) setState(() => _linking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.inviteTo(widget.groupName), style: context.text.titleLarge),
            AppSpacing.gapLg,
            AppTextField(
              label: s.email,
              controller: _email,
              hint: 'nama@email.com',
              icon: Icons.alternate_email_rounded,
              keyboardType: TextInputType.emailAddress,
              validator: Validators.email,
            ),
            AppSpacing.gapSm,
            LoadingButton(label: s.sendInvite, icon: Icons.send_rounded, loading: _sending, onPressed: _invite),
            AppSpacing.gapXs,
            Text(s.inviteEmailNote, style: context.text.bodySmall),
            AppSpacing.gapLg,
            Row(children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Text(s.or, style: context.text.bodySmall),
              ),
              const Expanded(child: Divider()),
            ]),
            AppSpacing.gapLg,
            OutlinedButton.icon(
              onPressed: _linking ? null : _makeLink,
              icon: _linking
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.link_rounded),
              label: Text(s.copyInviteLink),
            ),
            AppSpacing.gapXs,
            Text(s.inviteLinkNote, style: context.text.bodySmall),
            if (_link != null) ...[
              AppSpacing.gapLg,
              if (_sentTo != null) InlineMessage.success(s.inviteCreatedFor(_sentTo!)),
              AppSpacing.gapSm,
              Container(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.xs, AppSpacing.xs),
                decoration: BoxDecoration(color: p.surfaceMuted, borderRadius: AppRadius.mdAll),
                child: Row(
                  children: [
                    Expanded(
                      child: SelectableText(_link!, style: context.text.bodySmall, maxLines: 2),
                    ),
                    IconButton(
                      tooltip: s.copy,
                      onPressed: () => _copy(_link!),
                      icon: const Icon(Icons.copy_rounded),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
