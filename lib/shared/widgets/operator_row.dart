import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';

/// A thin row of calculator keys that insert +, −, ×, ÷ (and backspace) into an
/// amount field — the phone number keypad has no operators, so amount inputs
/// that accept expressions (see Money.evaluate) show this underneath.
///
/// When [targetOf] is given it inserts into whichever controller it returns at
/// tap time (for forms with several amount fields sharing one bar); otherwise
/// it uses [controller].
class OperatorRow extends StatelessWidget {
  const OperatorRow({super.key, this.controller, this.targetOf, this.enabled = true});

  final TextEditingController? controller;
  final TextEditingController? Function()? targetOf;
  final bool enabled;

  static const _ops = ['+', '−', '×', '÷'];
  static const _insert = {'+': '+', '−': '-', '×': 'x', '÷': ':'};

  void _tap(String label) {
    final c = targetOf?.call() ?? controller;
    if (c == null) return;
    HapticFeedback.selectionClick();
    final sel = c.selection;
    final text = c.text;
    final start = sel.start < 0 ? text.length : sel.start;
    final end = sel.end < 0 ? text.length : sel.end;

    if (label == '⌫') {
      if (start == end) {
        if (start == 0) return;
        c.value = TextEditingValue(
          text: text.replaceRange(start - 1, start, ''),
          selection: TextSelection.collapsed(offset: start - 1),
        );
      } else {
        c.value = TextEditingValue(
          text: text.replaceRange(start, end, ''),
          selection: TextSelection.collapsed(offset: start),
        );
      }
      return;
    }

    final ins = _insert[label]!;
    c.value = TextEditingValue(
      text: text.replaceRange(start, end, ins),
      selection: TextSelection.collapsed(offset: start + ins.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget key(String label) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Material(
              color: p.surfaceMuted,
              shape: RoundedRectangleBorder(borderRadius: AppRadius.smAll),
              child: InkWell(
                borderRadius: AppRadius.smAll,
                onTap: enabled ? () => _tap(label) : null,
                child: SizedBox(
                  height: 40,
                  child: Center(
                    child: label == '⌫'
                        ? Icon(Icons.backspace_outlined, size: 18, color: p.textSecondary)
                        : Text(label,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: enabled ? p.textPrimary : p.textTertiary,
                            )),
                  ),
                ),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(children: [for (final o in _ops) key(o), key('⌫')]),
    );
  }
}
