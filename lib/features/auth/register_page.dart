import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_service.dart';
import '../../core/constants/locale_data.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';
import 'widgets/auth_scaffold.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _form = GlobalKey<FormState>();
  final _currencyKey = GlobalKey<FormFieldState<String>>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _country;
  String? _currency;
  bool _currencyTouched = false;
  bool _loading = false;
  bool _resending = false;
  String? _error;
  String? _sentTo;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _onCountry(String code) {
    setState(() => _country = code);
    // Suggest the country's currency until the user picks one manually.
    if (!_currencyTouched) {
      final c = LocaleData.country(code)?.currency;
      if (c != null) {
        _currency = c;
        _currencyKey.currentState?.didChange(c);
      }
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final needsConfirm = await AuthService.signUp(
        fullName: _name.text,
        email: _email.text,
        password: _password.text,
        country: _country!,
        currency: _currency!,
      );
      if (needsConfirm && mounted) setState(() => _sentTo = _email.text.trim());
      // Otherwise the router moves to Home automatically.
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    try {
      await AuthService.resendConfirmation(_sentTo!);
      if (mounted) AppToast.success(context, 'Confirmation email sent again.');
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_sentTo != null) {
      return AuthScaffold(
        title: 'Almost there',
        subtitle: 'Confirm your email to activate your account.',
        child: AuthSuccessView(
          icon: Icons.mark_email_read_outlined,
          title: 'Check your inbox',
          message: 'We sent a confirmation link to $_sentTo. '
              'Open it on this device, then sign in.',
          actions: [
            LoadingButton(
              label: 'Back to sign in',
              onPressed: () => context.go(AppRoutes.login),
            ),
            TextButton(
              onPressed: _resending ? null : _resend,
              child: Text(_resending ? 'Sending…' : 'Resend email'),
            ),
          ],
        ),
      );
    }

    return AuthScaffold(
      title: 'Create account',
      subtitle: 'Track personal finances and split bills in one place.',
      footer: AuthFooterLink(
        text: 'Already have an account?',
        action: 'Sign in',
        onTap: () => context.go(AppRoutes.login),
      ),
      child: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                label: 'Full name',
                controller: _name,
                hint: 'Your name',
                icon: Icons.person_outline_rounded,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                validator: Validators.fullName,
              ),
              AppSpacing.gapLg,
              AppTextField(
                label: 'Email',
                controller: _email,
                hint: 'you@example.com',
                icon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: Validators.email,
              ),
              AppSpacing.gapLg,
              SelectField<String>(
                label: 'Country',
                hint: 'Select your country',
                options: [
                  for (final c in LocaleData.countries)
                    SelectOption(value: c.code, label: c.name, leading: c.flag),
                ],
                onChanged: _onCountry,
                validator: (v) => v == null ? 'Select your country' : null,
              ),
              AppSpacing.gapLg,
              SelectField<String>(
                key: _currencyKey,
                label: 'Preferred currency',
                hint: 'Select currency',
                options: [
                  for (final c in LocaleData.currencies)
                    SelectOption(
                      value: c.code,
                      label: '${c.code} · ${c.name}',
                      leading: c.symbol,
                    ),
                ],
                onChanged: (v) => setState(() {
                  _currency = v;
                  _currencyTouched = true;
                }),
                validator: (v) => v == null ? 'Select a currency' : null,
              ),
              AppSpacing.gapLg,
              PasswordField(
                label: 'Password',
                controller: _password,
                isNew: true,
                validator: Validators.newPassword,
              ),
              AppSpacing.gapLg,
              PasswordField(
                label: 'Confirm password',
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
                label: 'Create account',
                loading: _loading,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
