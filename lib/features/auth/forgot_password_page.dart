import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_service.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';
import 'widgets/auth_scaffold.dart';
import '../../core/i18n/locale_controller.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _loading = false;
  String? _error;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await AuthService.sendPasswordReset(_email.text);
      setState(() => _sent = true);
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
      showBack: true,
      title: s.resetPassword,
      subtitle: s.resetPasswordSub,
      child: _sent
          ? AuthSuccessView(
              icon: Icons.mark_email_read_outlined,
              title: s.emailSent,
              message: s.emailSentMsg(_email.text.trim()),
              actions: [
                LoadingButton(
                  label: s.backToSignIn,
                  onPressed: () => context.go(AppRoutes.login),
                ),
              ],
            )
          : Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppTextField(
                    label: s.email,
                    controller: _email,
                    hint: s.emailHint,
                    icon: Icons.mail_outline_rounded,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    validator: Validators.email,
                  ),
                  if (_error != null) ...[
                    AppSpacing.gapLg,
                    InlineMessage.error(_error!),
                  ],
                  AppSpacing.gapXl,
                  LoadingButton(
                    label: s.sendResetLink,
                    loading: _loading,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
    );
  }
}
