import 'package:flutter/material.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/auth/auth_service.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';
import 'widgets/auth_scaffold.dart';
import '../../core/i18n/locale_controller.dart';

/// Opened from the password-recovery email link.
class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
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
      await AuthService.setNewPassword(_password.text);
      if (!mounted) return;
      AppToast.success(context, context.s.passwordUpdatedSignedIn);
      AuthController.instance.endPasswordRecovery(); // → router goes Home
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return AuthScaffold(
      title: s.setNewPassword,
      subtitle: s.setNewPasswordSub,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PasswordField(
              label: s.newPassword,
              controller: _password,
              isNew: true,
              validator: Validators.newPassword,
            ),
            AppSpacing.gapLg,
            PasswordField(
              label: s.confirmNewPassword,
              controller: _confirm,
              isNew: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              validator: Validators.confirm(_password),
            ),
            if (_error != null) ...[
              AppSpacing.gapLg,
              InlineMessage.error(_error!),
            ],
            AppSpacing.gapXl,
            LoadingButton(
              label: s.updatePassword,
              loading: _loading,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
