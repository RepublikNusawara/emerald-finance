import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/auth/auth_service.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';
import 'widgets/auth_scaffold.dart';
import 'widgets/social_sign_in.dart';
import '../../core/i18n/locale_controller.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _remember = true;
  bool _loading = false;
  bool _resending = false;
  String? _error;
  String? _info;
  bool _needsConfirm = false;

  @override
  void initState() {
    super.initState();
    _info = AuthController.instance.takeNotice();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
      _needsConfirm = false;
    });
    try {
      await AuthService.signIn(
        email: _email.text,
        password: _password.text,
        remember: _remember,
      );
      // Router redirects to Home automatically on success.
    } catch (e) {
      final msg = '$e';
      setState(() {
        _error = msg;
        _needsConfirm = msg == currentStrings.errEmailNotConfirmed;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    try {
      await AuthService.resendConfirmation(_email.text);
      if (mounted) AppToast.success(context, context.s.confirmationSent);
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    return AuthScaffold(
      title: s.welcomeBack,
      subtitle: s.signInSub,
      footer: AuthFooterLink(
        text: s.noAccountQ,
        action: s.createOne,
        onTap: () => context.go(AppRoutes.register),
      ),
      child: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!AuthController.instance.isConfigured) ...[
                InlineMessage.error(s.noBackendBuild),
                AppSpacing.gapLg,
              ],
              if (_info != null) ...[
                InlineMessage.info(_info!),
                AppSpacing.gapLg,
              ],
              AppTextField(
                label: s.email,
                controller: _email,
                hint: s.emailHint,
                icon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: Validators.email,
              ),
              AppSpacing.gapLg,
              PasswordField(
                label: s.password,
                controller: _password,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                validator: (v) => Validators.required(v, s.password),
              ),
              AppSpacing.gapSm,
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: AppRadius.smAll,
                      onTap: () => setState(() => _remember = !_remember),
                      child: Row(
                        children: [
                          Checkbox(
                            value: _remember,
                            onChanged: (v) =>
                                setState(() => _remember = v ?? true),
                          ),
                          Flexible(
                            child: Text(
                              s.rememberMe,
                              style: context.text.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.push(AppRoutes.forgotPassword),
                    child: Text(s.forgotPasswordQ),
                  ),
                ],
              ),
              if (_error != null) ...[
                AppSpacing.gapSm,
                InlineMessage.error(_error!),
                if (_needsConfirm)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _resending ? null : _resend,
                      icon: _resending
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.forward_to_inbox_rounded),
                      label: Text(s.resendConfirmation),
                    ),
                  ),
              ],
              AppSpacing.gapLg,
              LoadingButton(
                label: s.signIn,
                loading: _loading,
                onPressed: _submit,
              ),
              AppSpacing.gapXl,
              SocialSignIn(remember: _remember),
              AppSpacing.gapSm,
              Text(
                s.privacyNote,
                textAlign: TextAlign.center,
                style: context.text.bodySmall?.copyWith(color: p.textTertiary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
