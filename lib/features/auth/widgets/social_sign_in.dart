import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import '../../../core/i18n/locale_controller.dart';

/// Google / Apple buttons. Providers that are not enabled in Supabase yet
/// are shown as "Setup needed" instead of failing silently.
class SocialSignIn extends StatefulWidget {
  const SocialSignIn({super.key, required this.remember});

  final bool remember;

  @override
  State<SocialSignIn> createState() => _SocialSignInState();
}

class _SocialSignInState extends State<SocialSignIn> {
  late final Future<Set<String>> _providers = AuthService.enabledProviders();
  OAuthProvider? _busy;

  Future<void> _start(OAuthProvider provider, bool enabled, String name) async {
    if (!enabled) {
      AppToast.error(context, context.s.signInNotSetUp(name));
      return;
    }
    setState(() => _busy = provider);
    try {
      await AuthService.signInWithProvider(provider, remember: widget.remember);
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    return FutureBuilder<Set<String>>(
      future: _providers,
      builder: (context, snap) {
        final enabled = snap.data ?? const <String>{};
        final ready = snap.connectionState == ConnectionState.done;

        Widget button(OAuthProvider provider, String name, IconData icon) {
          final on = enabled.contains(provider.name);
          return _SocialButton(
            label: s.continueWith(name),
            icon: icon,
            loading: _busy == provider,
            badge: ready && !on ? s.setupNeeded : null,
            onTap: _busy != null
                ? null
                : () => _start(provider, on, name),
          );
        }

        return Column(
          children: [
            Row(
              children: [
                Expanded(child: Divider(color: p.border)),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Text(s.or, style: context.text.bodySmall),
                ),
                Expanded(child: Divider(color: p.border)),
              ],
            ),
            AppSpacing.gapLg,
            button(OAuthProvider.google, 'Google',
                Icons.g_mobiledata_rounded),
            AppSpacing.gapMd,
            button(OAuthProvider.apple, 'Apple', Icons.apple),
          ],
        );
      },
    );
  }
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.loading = false,
    this.badge,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool loading;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onTap,
        child: Row(
          children: [
            loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(icon, size: 26, color: p.textPrimary),
            AppSpacing.gapMd,
            Expanded(child: Text(label)),
            if (badge != null)
              Text(
                badge!,
                style: context.text.labelSmall?.copyWith(color: p.warning),
              ),
          ],
        ),
      ),
    );
  }
}
