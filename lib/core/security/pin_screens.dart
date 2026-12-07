import 'package:flutter/material.dart';

import '../../shared/widgets/widgets.dart';
import '../auth/auth_service.dart';
import '../i18n/locale_controller.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import 'app_lock.dart';
import 'biometrics.dart';

/// Dots + number pad. Calls [onComplete] when [autoLength] digits are typed,
/// or shows a confirm button when [autoLength] is null (4–6 digits).
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.title,
    required this.onComplete,
    this.subtitle,
    this.autoLength,
    this.error,
    this.confirmLabel,
  });

  final String title;
  final String? subtitle;
  final int? autoLength;
  final String? error;
  final String? confirmLabel;

  /// Returns true to keep the typed digits, false to clear them.
  final Future<bool> Function(String pin) onComplete;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _pin = '';
  bool _busy = false;

  @override
  void didUpdateWidget(PinPad old) {
    super.didUpdateWidget(old);
    if (old.title != widget.title) _pin = '';
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _busy = true);
    final keep = await widget.onComplete(_pin);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!keep) _pin = '';
    });
  }

  void _tap(String d) {
    if (_busy || _pin.length >= AppLock.maxLength) return;
    setState(() => _pin += d);
    if (widget.autoLength != null && _pin.length == widget.autoLength) _submit();
  }

  void _back() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final primary = Theme.of(context).colorScheme.primary;
    final dots = widget.autoLength ?? AppLock.maxLength;
    Widget key(String d) => _Key(label: d, onTap: () => _tap(d));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.title, style: context.text.titleLarge, textAlign: TextAlign.center),
        if (widget.subtitle != null) ...[
          AppSpacing.gapXs,
          Text(widget.subtitle!, style: context.text.bodySmall, textAlign: TextAlign.center),
        ],
        AppSpacing.gapXl,
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < dots; i++)
              Container(
                width: 14,
                height: 14,
                margin: const EdgeInsets.symmetric(horizontal: 7),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < _pin.length ? primary : Colors.transparent,
                  border: Border.all(
                    color: i < _pin.length ? primary : p.border,
                    width: 1.5,
                  ),
                ),
              ),
          ],
        ),
        SizedBox(
          height: 36,
          child: Center(
            child: widget.error == null
                ? null
                : Text(widget.error!, style: context.text.bodySmall?.copyWith(color: p.expense)),
          ),
        ),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final d in row) key(d)]),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 88, height: 72),
            key('0'),
            _Key(icon: Icons.backspace_outlined, onTap: _back),
          ],
        ),
        if (widget.autoLength == null) ...[
          AppSpacing.gapMd,
          SizedBox(
            width: 240,
            child: FilledButton(
              onPressed: AppLock.validFormat(_pin) && !_busy ? _submit : null,
              child: Text(widget.confirmLabel ?? context.s.pinNext),
            ),
          ),
        ],
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({this.label, this.icon, required this.onTap});

  final String? label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: SizedBox(
          width: 72,
          height: 64,
          child: Material(
            color: label == null ? Colors.transparent : context.palette.surfaceMuted,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: Center(
                child: label != null
                    ? Text(label!, style: context.text.headlineSmall)
                    : Icon(icon, size: 24),
              ),
            ),
          ),
        ),
      );
}

/// Full-screen lock shown over the whole app while [AppLock] is locked.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String? _error;
  bool _bioBusy = false;

  // The lock sits above the app's navigator, so no dialogs here.
  bool _confirmForgot = false;

  @override
  void initState() {
    super.initState();
    if (AppLock.instance.biometricEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tryBiometric());
    }
  }

  Future<void> _tryBiometric() async {
    if (_bioBusy || !AppLock.instance.biometricEnabled) return;
    setState(() => _bioBusy = true);
    final ok = await Biometrics.authenticate(context.s.unlockWithBiometrics);
    if (!mounted) return;
    setState(() => _bioBusy = false);
    if (ok) AppLock.instance.unlockWithBiometric();
  }

  Future<void> _forgot() async {
    await AppLock.instance.disable();
    try {
      await AuthService.signOut();
    } catch (_) {/* already signed out */}
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final lock = AppLock.instance;
    final tooMany = lock.failedAttempts >= AppLock.maxAttempts;
    return Material(
      color: context.palette.background,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrandLogo(size: 64),
                AppSpacing.gapLg,
                PinPad(
                  title: s.enterPin,
                  autoLength: lock.pinLength,
                  error: tooMany ? s.pinTooManyTries : _error,
                  onComplete: (pin) async {
                    if (lock.unlock(pin)) return true;
                    setState(() => _error = s.pinWrong);
                    return false;
                  },
                ),
                if (lock.biometricEnabled) ...[
                  AppSpacing.gapSm,
                  TextButton.icon(
                    onPressed: _bioBusy ? null : _tryBiometric,
                    icon: const Icon(Icons.fingerprint_rounded),
                    label: Text(s.unlockWithBiometrics),
                  ),
                ],
                AppSpacing.gapMd,
                if (!_confirmForgot)
                  TextButton(
                    onPressed: () => setState(() => _confirmForgot = true),
                    child: Text(s.forgotPin),
                  )
                else ...[
                  Text(s.forgotPinMsg, style: context.text.bodySmall, textAlign: TextAlign.center),
                  AppSpacing.gapSm,
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () => setState(() => _confirmForgot = false),
                        child: Text(s.cancel),
                      ),
                      AppSpacing.gapSm,
                      FilledButton(onPressed: _forgot, child: Text(s.logOut)),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Settings → App PIN: turn on, change or turn off.
class PinSettingsPage extends StatefulWidget {
  const PinSettingsPage({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context, rootNavigator: true)
      .push(MaterialPageRoute<void>(builder: (_) => const PinSettingsPage()));

  @override
  State<PinSettingsPage> createState() => _PinSettingsPageState();
}

enum _Step { menu, current, newPin, confirm }

class _PinSettingsPageState extends State<PinSettingsPage> {
  final _lock = AppLock.instance;
  _Step _step = _Step.menu;
  bool _turningOff = false;
  String? _first;
  String? _error;
  bool _bioAvailable = false;

  @override
  void initState() {
    super.initState();
    Biometrics.available().then((v) {
      if (mounted) setState(() => _bioAvailable = v);
    });
  }

  Future<void> _toggleBiometric(bool on) async {
    if (on) {
      final ok = await Biometrics.authenticate(context.s.enableBiometricsReason);
      if (!ok) return;
    }
    await _lock.setBiometric(on);
    if (!mounted) return;
    setState(() {});
    AppToast.success(context, on ? context.s.biometricsOnMsg : context.s.biometricsOffMsg);
  }

  void _go(_Step step, {bool turningOff = false}) => setState(() {
        _step = step;
        _turningOff = turningOff;
        _error = null;
        if (step == _Step.newPin) _first = null;
      });

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final on = _lock.enabled;
    return PageScaffold(
      title: s.appPin,
      children: [
        if (_step == _Step.menu) ...[
          InlineMessage.info(s.appPinNote),
          AppSpacing.gapLg,
          MenuGroup(
            children: [
              if (!on)
                MenuTile(
                  icon: Icons.pin_outlined,
                  title: s.turnOnPin,
                  onTap: () => _go(_Step.newPin),
                )
              else ...[
                MenuTile(
                  icon: Icons.password_rounded,
                  title: s.changePin,
                  onTap: () => _go(_Step.current),
                ),
                if (_bioAvailable)
                  MenuTile(
                    icon: Icons.fingerprint_rounded,
                    title: s.biometricUnlock,
                    subtitle: s.biometricUnlockNote,
                    trailing: Switch(
                      value: _lock.biometricEnabled,
                      onChanged: (v) => _toggleBiometric(v),
                    ),
                    onTap: () => _toggleBiometric(!_lock.biometricEnabled),
                  ),
                MenuTile(
                  icon: Icons.lock_open_rounded,
                  title: s.turnOffPin,
                  color: context.palette.expense,
                  onTap: () => _go(_Step.current, turningOff: true),
                ),
              ],
            ],
          ),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.lg),
            child: switch (_step) {
              _Step.current => PinPad(
                  key: const ValueKey('cur'),
                  title: s.enterCurrentPin,
                  autoLength: _lock.pinLength,
                  error: _error,
                  onComplete: (pin) async {
                    if (!_lock.check(pin)) {
                      setState(() => _error = s.pinWrong);
                      return false;
                    }
                    if (_turningOff) {
                      await _lock.disable();
                      if (!mounted) return false;
                      AppToast.success(context, s.pinTurnedOff);
                      _go(_Step.menu);
                    } else {
                      _go(_Step.newPin);
                    }
                    return false;
                  },
                ),
              _Step.newPin => PinPad(
                  key: const ValueKey('new'),
                  title: s.createPin,
                  subtitle: s.pinLengthHint,
                  error: _error,
                  onComplete: (pin) async {
                    _first = pin;
                    setState(() {
                      _step = _Step.confirm;
                      _error = null;
                    });
                    return false;
                  },
                ),
              _Step.confirm => PinPad(
                  key: const ValueKey('confirm'),
                  title: s.confirmPin,
                  autoLength: _first?.length,
                  error: _error,
                  onComplete: (pin) async {
                    if (pin != _first) {
                      setState(() {
                        _step = _Step.newPin;
                        _error = s.pinMismatch;
                      });
                      return false;
                    }
                    await _lock.setPin(pin);
                    if (!mounted) return false;
                    AppToast.success(context, s.pinSaved);
                    _go(_Step.menu);
                    return false;
                  },
                ),
              _Step.menu => const SizedBox.shrink(),
            },
          ),
      ],
    );
  }
}
