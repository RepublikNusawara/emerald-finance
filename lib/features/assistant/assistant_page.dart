import 'package:flutter/material.dart';

import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';
import 'data/ai_repository.dart';

/// Chat with an assistant that answers from the user's own records only.
/// It is read-only: it cannot change any financial data.
class AssistantPage extends StatefulWidget {
  const AssistantPage({super.key});

  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<AiMessage> _messages = [];
  bool? _connected;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final c = await AiRepository.isConnected(refresh: true);
    if (mounted) setState(() => _connected = c);
  }

  Future<void> _send([String? text]) async {
    final q = (text ?? _input.text).trim();
    if (q.isEmpty || _sending || _connected != true) return;
    setState(() {
      _messages.add(AiMessage('user', q));
      _input.clear();
      _sending = true;
      _error = null;
    });
    try {
      final reply = await AiRepository.ask(_messages, language: context.s.code);
      if (!mounted) return;
      setState(() => _messages.add(AiMessage('assistant', reply)));
    } on AiNotConnected {
      if (mounted) setState(() => _connected = false);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _sending = false);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final examples = [s.aiQ1, s.aiQ2, s.aiQ3, s.aiQ4, s.aiQ5, s.aiQ6];
    final enabled = _connected == true;

    return Scaffold(
      appBar: AppBar(title: Text(s.aiAssistant)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  if (_connected == null)
                    const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
                  else if (!enabled) ...[
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Icon(Icons.link_off_rounded, color: p.warning),
                            AppSpacing.gapSm,
                            Expanded(child: Text(s.aiNotConnectedTitle, style: context.text.titleSmall)),
                          ]),
                          AppSpacing.gapSm,
                          Text(s.aiNotConnectedMsg, style: context.text.bodyMedium),
                        ],
                      ),
                    ),
                  ] else
                    InlineMessage.info(s.aiPrivacyNote),
                  AppSpacing.gapLg,
                  if (_messages.isEmpty) ...[
                    Text(s.tryAsking, style: context.text.labelMedium),
                    AppSpacing.gapSm,
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final q in examples)
                          ActionChip(label: Text(q), onPressed: enabled ? () => _send(q) : null),
                      ],
                    ),
                  ],
                  for (final m in _messages)
                    Align(
                      alignment: m.role == 'user' ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                        padding: const EdgeInsets.all(AppSpacing.md),
                        constraints: const BoxConstraints(maxWidth: 560),
                        decoration: BoxDecoration(
                          color: m.role == 'user' ? context.colors.primary : p.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: m.role == 'user' ? null : Border.all(color: p.border),
                        ),
                        child: SelectableText(
                          m.content,
                          style: context.text.bodyMedium?.copyWith(color: m.role == 'user' ? Colors.white : null),
                        ),
                      ),
                    ),
                  if (_sending)
                    const Padding(
                      padding: EdgeInsets.all(AppSpacing.md),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                      ),
                    ),
                  if (_error != null) ...[AppSpacing.gapSm, InlineMessage.error(_error!)],
                  if (_messages.isNotEmpty) ...[
                    AppSpacing.gapSm,
                    Text(s.aiEstimateNote, style: context.text.bodySmall),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      enabled: enabled && !_sending,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(hintText: enabled ? s.askAboutMoney : s.aiNotConnectedShort),
                    ),
                  ),
                  AppSpacing.gapSm,
                  IconButton.filled(
                    onPressed: enabled && !_sending ? () => _send() : null,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
