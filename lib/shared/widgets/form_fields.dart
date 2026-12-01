import 'package:flutter/material.dart';

import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';

/// Labelled text input used by every form.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.icon,
    this.validator,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.autofillHints,
    this.enabled = true,
    this.onSubmitted,
    this.textCapitalization = TextCapitalization.none,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final IconData? icon;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final Iterable<String>? autofillHints;
  final bool enabled;
  final ValueChanged<String>? onSubmitted;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    return _Labelled(
      label: label,
      child: TextFormField(
        controller: controller,
        enabled: enabled,
        validator: validator,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        autofillHints: autofillHints,
        onFieldSubmitted: onSubmitted,
        textCapitalization: textCapitalization,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: icon == null ? null : Icon(icon),
        ),
      ),
    );
  }
}

/// Password input with show/hide toggle.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.label,
    required this.controller,
    this.validator,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.isNew = false,
  });

  final String label;
  final TextEditingController controller;
  final FormFieldValidator<String>? validator;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;

  /// True for sign-up / change password (affects autofill).
  final bool isNew;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return _Labelled(
      label: widget.label,
      child: TextFormField(
        controller: widget.controller,
        obscureText: _obscure,
        validator: widget.validator,
        textInputAction: widget.textInputAction,
        onFieldSubmitted: widget.onSubmitted,
        autofillHints: [
          widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
        ],
        decoration: InputDecoration(
          hintText: '••••••••',
          prefixIcon: const Icon(Icons.lock_outline_rounded),
          suffixIcon: IconButton(
            tooltip: _obscure ? context.s.showPassword : context.s.hidePassword,
            icon: Icon(
              _obscure
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        ),
      ),
    );
  }
}

/// Option for [SelectField].
class SelectOption<T> {
  const SelectOption({
    required this.value,
    required this.label,
    this.leading,
    this.subtitle,
    this.icon,
    this.iconColor,
  });

  final T value;
  final String label;
  final String? leading;
  final String? subtitle;

  /// Optional icon shown instead of [leading] text.
  final IconData? icon;
  final Color? iconColor;
}

/// Tappable field that opens a searchable bottom-sheet picker.
class SelectField<T> extends FormField<T> {
  SelectField({
    super.key,
    required String label,
    required List<SelectOption<T>> options,
    required ValueChanged<T> onChanged,
    super.initialValue,
    super.validator,
    IconData icon = Icons.expand_more_rounded,
    String? hint,
    bool searchable = true,
  }) : super(
          builder: (state) {
            final context = state.context;
            SelectOption<T>? selected;
            for (final o in options) {
              if (o.value == state.value) selected = o;
            }
            return _Labelled(
              label: label,
              child: InkWell(
                borderRadius: AppRadius.mdAll,
                onTap: () async {
                  final picked = await _SelectSheet.show<T>(
                    context,
                    title: label,
                    options: options,
                    selected: state.value,
                    searchable: searchable,
                  );
                  if (picked != null) {
                    state.didChange(picked);
                    onChanged(picked);
                  }
                },
                child: InputDecorator(
                  isEmpty: selected == null,
                  decoration: InputDecoration(
                    hintText: hint ?? context.s.select,
                    errorText: state.errorText,
                    prefixIcon: selected?.icon != null
                        ? Icon(selected!.icon, color: selected.iconColor)
                        : selected?.leading == null
                        ? null
                        : Padding(
                            padding: const EdgeInsets.only(
                              left: AppSpacing.md,
                              right: AppSpacing.sm,
                            ),
                            child: Text(
                              selected!.leading!,
                              style: const TextStyle(fontSize: 20),
                            ),
                          ),
                    prefixIconConstraints:
                        const BoxConstraints(minWidth: 0, minHeight: 0),
                    suffixIcon: Icon(icon),
                  ),
                  child: selected == null
                      ? null
                      : Text(
                          selected.label,
                          style: context.text.bodyLarge,
                          overflow: TextOverflow.ellipsis,
                        ),
                ),
              ),
            );
          },
        );
}

class _SelectSheet<T> extends StatefulWidget {
  const _SelectSheet({
    required this.title,
    required this.options,
    required this.selected,
    required this.searchable,
  });

  final String title;
  final List<SelectOption<T>> options;
  final T? selected;
  final bool searchable;

  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required List<SelectOption<T>> options,
    required T? selected,
    required bool searchable,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: searchable ? 0.85 : null,
        child: _SelectSheet<T>(
          title: title,
          options: options,
          selected: selected,
          searchable: searchable,
        ),
      ),
    );
  }

  @override
  State<_SelectSheet<T>> createState() => _SelectSheetState<T>();
}

class _SelectSheetState<T> extends State<_SelectSheet<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final q = _query.toLowerCase();
    final items = widget.options
        .where((o) =>
            q.isEmpty ||
            o.label.toLowerCase().contains(q) ||
            (o.subtitle?.toLowerCase().contains(q) ?? false))
        .toList();

    final list = ListView.builder(
      shrinkWrap: !widget.searchable,
      itemCount: items.length,
      itemBuilder: (context, i) {
        final o = items[i];
        final isSel = o.value == widget.selected;
        return ListTile(
          leading: o.icon != null
              ? Icon(o.icon, color: o.iconColor)
              : o.leading == null
                  ? null
                  : Text(o.leading!, style: const TextStyle(fontSize: 22)),
          title: Text(o.label, style: context.text.titleSmall),
          subtitle: o.subtitle == null
              ? null
              : Text(o.subtitle!, style: context.text.bodySmall),
          trailing: isSel
              ? Icon(Icons.check_rounded, color: context.colors.primary)
              : null,
          onTap: () => Navigator.of(context).pop(o.value),
        );
      },
    );

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            child: Text(widget.title, style: context.text.headlineSmall),
          ),
          if (widget.searchable)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.md,
                AppSpacing.page,
                AppSpacing.sm,
              ),
              child: TextField(
                autofocus: false,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: context.s.search,
                  prefixIcon:
                      Icon(Icons.search_rounded, color: p.textTertiary),
                ),
              ),
            ),
          if (widget.searchable) Expanded(child: list) else list,
          AppSpacing.gapSm,
        ],
      ),
    );
  }
}

class _Labelled extends StatelessWidget {
  const _Labelled({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: AppSpacing.xs, bottom: 6),
          child: Text(label, style: context.text.labelMedium),
        ),
        child,
      ],
    );
  }
}

/// Shared validators (messages follow the current app language).
abstract final class Validators {
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  static String? required(String? v, String field) =>
      (v == null || v.trim().isEmpty) ? currentStrings.isRequired(field) : null;

  static String? email(String? v) {
    final t = currentStrings;
    if (v == null || v.trim().isEmpty) return t.vEmailRequired;
    return _email.hasMatch(v.trim()) ? null : t.vEmailInvalid;
  }

  /// Min 8 chars, at least one letter and one number.
  static String? newPassword(String? v) {
    final t = currentStrings;
    if (v == null || v.isEmpty) return t.vPasswordRequired;
    if (v.length < 8) return t.vPasswordMin;
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
      return t.vPasswordMix;
    }
    return null;
  }

  static FormFieldValidator<String> confirm(TextEditingController other) =>
      (v) => v != other.text ? currentStrings.vPasswordsMismatch : null;

  static String? fullName(String? v) {
    final t = currentStrings;
    if (v == null || v.trim().length < 2) return t.vFullName;
    if (v.trim().length > 100) return t.vNameTooLong;
    return null;
  }
}
