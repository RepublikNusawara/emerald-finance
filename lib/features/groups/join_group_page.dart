import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/auth/session_prefs.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';
import 'data/group_models.dart';
import 'data/group_repository.dart';
import 'ui/group_visuals.dart';

/// Landing page for an invitation link (/join/:token). Works signed out:
/// the token is remembered and the user returns here after signing in.
class JoinGroupPage extends StatefulWidget {
  const JoinGroupPage({super.key, required this.token});

  final String token;

  @override
  State<JoinGroupPage> createState() => _JoinGroupPageState();
}

class _JoinGroupPageState extends State<JoinGroupPage> {
  InvitePreview? _preview;
  String? _error;
  bool _loading = true;
  bool _joining = false;

  bool get _signedIn => AuthController.instance.isSignedIn;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await GroupRepository.preview(widget.token);
      if (mounted) setState(() => _preview = p);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _signIn() async {
    await SessionPrefs.setPendingInvite(widget.token);
    if (mounted) context.go(AppRoutes.login);
  }

  Future<void> _join() async {
    setState(() => _joining = true);
    try {
      final gid = await GroupRepository.acceptInvitation(widget.token);
      await SessionPrefs.setPendingInvite(null);
      GroupEvents.instance.changed();
      if (!mounted) return;
      final pv = _preview;
      AppToast.success(
        context,
        pv != null && pv.isGuestClaim ? context.s.claimedRecords(pv.guestName!) : context.s.joinedGroup(pv?.name ?? ''),
      );
      context.go(AppRoutes.groups);
      context.push(AppRoutes.groupDetails(gid));
    } catch (e) {
      if (mounted) {
        setState(() => _joining = false);
        AppToast.error(context, '$e');
      }
    }
  }

  Future<void> _dismiss() async {
    await SessionPrefs.setPendingInvite(null);
    if (mounted) context.go(_signedIn ? AppRoutes.groups : AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = _preview;

    Widget body;
    if (_loading || _error != null) {
      body = AsyncStateView(loading: _loading, error: _error, onRetry: _load);
    } else if (p == null || !p.valid) {
      body = AppCard(
        child: PlaceholderState(
          icon: Icons.link_off_rounded,
          title: s.inviteExpiredTitle,
          message: s.errInviteInvalid,
          action: FilledButton(onPressed: _dismiss, child: Text(s.continueLabel)),
        ),
      );
    } else {
      body = AppCard(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: [
            GroupAvatar(type: p.type ?? GroupType.custom, size: 72),
            AppSpacing.gapMd,
            Text(s.invitedToJoin, style: context.text.bodySmall),
            AppSpacing.gapXs,
            Text(p.name ?? '', style: context.text.titleLarge, textAlign: TextAlign.center),
            AppSpacing.gapXs,
            Text(
              [
                if (p.type != null) GroupVisuals.typeName(s, p.type!),
                s.membersCount(p.memberCount),
                if (p.currency != null) p.currency!,
              ].join(' · '),
              style: context.text.bodySmall,
            ),
            if (p.invitedBy != null) ...[
              AppSpacing.gapSm,
              Text(s.invitedByName(p.invitedBy!), style: context.text.bodyMedium),
            ],
            if (p.email != null) ...[
              AppSpacing.gapMd,
              InlineMessage.info(s.inviteForEmail(p.email!)),
            ],
            if (p.isGuestClaim) ...[
              AppSpacing.gapMd,
              Text(s.claimTitle(p.guestName!), style: context.text.titleSmall, textAlign: TextAlign.center),
              AppSpacing.gapXs,
              InlineMessage.info(s.claimMsg(p.guestName!)),
            ],
            AppSpacing.gapXl,
            if (p.isGuestClaim && _signedIn)
              LoadingButton(label: s.claimAndJoin, loading: _joining, onPressed: _join)
            else if (p.alreadyMember)
              FilledButton(
                onPressed: () {
                  SessionPrefs.setPendingInvite(null);
                  context.go(AppRoutes.groups);
                  context.push(AppRoutes.groupDetails(p.groupId!));
                },
                child: Text(s.openGroup),
              )
            else if (_signedIn)
              LoadingButton(label: s.joinGroup, loading: _joining, onPressed: _join)
            else ...[
              FilledButton(onPressed: _signIn, child: Text(s.signInToJoin)),
              AppSpacing.gapXs,
              Text(s.signInToJoinNote, style: context.text.bodySmall, textAlign: TextAlign.center),
            ],
            AppSpacing.gapSm,
            TextButton(onPressed: _dismiss, child: Text(s.notNow)),
          ],
        ),
      );
    }

    return PageScaffold(title: s.joinGroup, children: [body]);
  }
}
