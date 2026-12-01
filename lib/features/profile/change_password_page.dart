import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/auth/auth_service.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  bool _sendingReset = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await AuthService.changePassword(
        currentPassword: _current.text,
        newPassword: _new.text,
      );
      if (!mounted) return;
      AppToast.success(context, 'Password changed.');
      context.pop();
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sendReset() async {
    final email = AuthController.instance.user?.email;
    if (email == null) return;
    setState(() => _sendingReset = true);
    try {
      await AuthService.sendPasswordReset(email);
      if (mounted) {
        AppToast.success(context, 'Link sent to $email to set a password.');
      }
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    } finally {
      if (mounted) setState(() => _sendingReset = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEmailUser = AuthController.instance.provider == 'email';

    if (!isEmailUser) {
      return PageScaffold(
        title: 'Change password',
        children: [
          const InlineMessage.info(
            'You signed in with a social account, so there is no password '
            'yet. We can email you a link to create one.',
          ),
          AppSpacing.gapLg,
          LoadingButton(
            label: 'Email me a link',
            loading: _sendingReset,
            onPressed: _sendReset,
          ),
        ],
      );
    }

    return PageScaffold(
      title: 'Change password',
      bottom: LoadingButton(
        label: 'Update password',
        loading: _loading,
        onPressed: _submit,
      ),
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PasswordField(
                  label: 'Current password',
                  controller: _current,
                  validator: (v) => Validators.required(v, 'Current password'),
                ),
                AppSpacing.gapLg,
                PasswordField(
                  label: 'New password',
                  controller: _new,
                  isNew: true,
                  validator: (v) {
                    final base = Validators.newPassword(v);
                    if (base != null) return base;
                    if (v == _current.text) {
                      return 'New password must be different';
                    }
                    return null;
                  },
                ),
                AppSpacing.gapLg,
                PasswordField(
                  label: 'Confirm new password',
                  controller: _confirm,
                  isNew: true,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  validator: Validators.confirm(_new),
                ),
                if (_error != null) ...[
                  AppSpacing.gapLg,
                  InlineMessage.error(_error!),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
