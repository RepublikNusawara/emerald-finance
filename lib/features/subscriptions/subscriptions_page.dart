import 'package:flutter/material.dart';

import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import '../finance/data/finance_events.dart';
import '../finance/data/finance_repository.dart';
import '../recurring/recurring_editor_page.dart';
import 'data/subscription_repository.dart';
import 'subscription_editor_page.dart';

abstract final class SubscriptionVisuals {
  static IconData icon(String? kind) => switch (kind) {
        'streaming' => Icons.live_tv_rounded,
        'music' => Icons.music_note_rounded,
        'fitness' => Icons.fitness_center_rounded,
        'software' => Icons.apps_rounded,
        'cloud' => Icons.cloud_outlined,
        'news' => Icons.newspaper_rounded,
        'gaming' => Icons.sports_esports_outlined,
        _ => Icons.autorenew_rounded,
      };

  static String kindName(S s, String? kind) => switch (kind) {
        'streaming' => s.skStreaming,
        'music' => s.skMusic,
        'fitness' => s.skFitness,
        'software' => s.skSoftware,
        'cloud' => s.skCloud,
        'news' => s.skNews,
        'gaming' => s.skGaming,
        _ => s.skOther,
      };
}

/// Netflix, Spotify, gym, software… with next payment, amount and frequency.
class SubscriptionsPage extends StatefulWidget {
  const SubscriptionsPage({super.key});

  @override
  State<SubscriptionsPage> createState() => _SubscriptionsPageState();
}

class _SubscriptionsPageState extends State<SubscriptionsPage> {
  final _events = FinanceEvents.instance;
  SubscriptionsOverview? _o;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _events.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _events.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final o = await SubscriptionRepository.overview();
      if (mounted) {
        setState(() {
          _o = o;
          _error = null;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _edit(String id) async {
    try {
      final rules = await FinanceRepository.recurring();
      final r = rules.where((x) => x.id == id);
      if (r.isEmpty || !mounted) return;
      await Navigator.of(context, rootNavigator: true)
          .push(MaterialPageRoute<void>(builder: (_) => RecurringEditorPage(rule: r.first)));
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final o = _o;
    return PageScaffold(
      title: s.subscriptions,
      bottom: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => SubscriptionEditorPage.open(context),
          icon: const Icon(Icons.add_rounded),
          label: Text(s.addSubscription),
        ),
      ),
      children: [
        if (o == null)
          AsyncStateView(loading: _loading, error: _error, onRetry: _load)
        else ...[
          if (o.totals.isNotEmpty)
            for (final t in o.totals) ...[
              AppCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.perMonth, style: context.text.bodySmall),
                          Text(Money.format(t.monthly, t.currency), style: AppTypography.amount(size: 22, color: p.expense)),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(s.perYear, style: context.text.bodySmall),
                        Text(Money.format(t.yearly, t.currency), style: context.text.titleSmall),
                        Text(s.activeCount(t.count), style: context.text.bodySmall),
                      ],
                    ),
                  ],
                ),
              ),
              AppSpacing.gapSm,
            ],
          AppSpacing.gapMd,
          if (o.items.isEmpty)
            AppCard(
              child: PlaceholderState(
                icon: Icons.autorenew_rounded,
                title: s.noSubscriptions,
                message: s.noSubscriptionsMsg,
                compact: true,
              ),
            )
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final x in o.items)
                    ListTile(
                      onTap: () => _edit(x.id),
                      leading: IconBadge(icon: SubscriptionVisuals.icon(x.kind), color: context.colors.primary),
                      title: Text(x.name),
                      subtitle: Text([
                        SubscriptionVisuals.kindName(s, x.kind),
                        s.frequencyName(x.frequency),
                        if (x.isActive && x.nextPayment != null) s.nextPaymentOn(DateLabels.short(x.nextPayment!, s)),
                        if (!x.isActive) s.paused,
                      ].join(' · ')),
                      trailing: Text(Money.format(x.amount, x.currency),
                          style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
            ),
          if (o.candidates.isNotEmpty) ...[
            AppSpacing.gapXl,
            SectionHeader(title: s.maybeSubscriptions),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final c in o.candidates)
                    ListTile(
                      title: Text(c.name),
                      subtitle: Text('${Money.format(c.amount, c.currency)} · ${s.frequencyName(c.frequency)}'),
                      trailing: TextButton(
                        onPressed: () => SubscriptionRepository.setSubscription(c.id, value: true),
                        child: Text(s.markAsSubscription),
                      ),
                    ),
                ],
              ),
            ),
          ],
          AppSpacing.gapSm,
          Text(s.subscriptionsNote, style: context.text.bodySmall),
        ],
      ],
    );
  }
}
