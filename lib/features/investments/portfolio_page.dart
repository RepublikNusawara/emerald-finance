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
import 'data/investment_repository.dart';

String _pct(double v) => '${v >= 0 ? '+' : ''}${v.toStringAsFixed(2)}%';
String _signed(double v, String cur) => '${v >= 0 ? '+' : '−'}${Money.format(v.abs(), cur)}';
String _time(DateTime t, S s) {
  final hm = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  final now = DateTime.now();
  final today = t.year == now.year && t.month == now.month && t.day == now.day;
  return today ? hm : '${DateLabels.short(t, s)} $hm';
}

/// Stock portfolio (IDX): holdings valued at delayed market prices.
class PortfolioPage extends StatefulWidget {
  const PortfolioPage({super.key});

  @override
  State<PortfolioPage> createState() => _PortfolioPageState();
}

class _PortfolioPageState extends State<PortfolioPage> {
  final _events = FinanceEvents.instance;
  Portfolio? _p;
  String? _error;
  bool _loading = true;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _events.addListener(_reload);
    _load();
  }

  @override
  void dispose() {
    _events.removeListener(_reload);
    super.dispose();
  }

  void _reload() => _load(refresh: false);

  Future<void> _load({bool refresh = true, bool force = false}) async {
    if (force) setState(() => _refreshing = true);
    try {
      final p = await InvestmentRepository.load(refresh: refresh, force: force);
      if (mounted) {
        setState(() {
          _p = p;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = _p;
    return PageScaffold(
      title: s.portfolio,
      actions: [
        IconButton(
          tooltip: s.refreshPrices,
          onPressed: _refreshing || p == null ? null : () => _load(force: true),
          icon: _refreshing
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.refresh_rounded),
        ),
      ],
      bottom: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => HoldingEditorPage.open(context),
          icon: const Icon(Icons.add_rounded),
          label: Text(s.addStock),
        ),
      ),
      children: [
        if (p == null)
          AsyncStateView(loading: _loading, error: _error, onRetry: _load)
        else if (p.holdings.isEmpty)
          AppCard(
            child: PlaceholderState(
              icon: Icons.show_chart_rounded,
              title: s.noStocksYet,
              message: s.noStocksYetMsg,
              compact: true,
            ),
          )
        else ...[
          _Summary(portfolio: p),
          AppSpacing.gapSm,
          if (p.priceError != null) ...[
            InlineMessage.error(s.pricesRefreshFailed),
            AppSpacing.gapSm,
          ],
          if (p.updatedAt != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: Text(s.pricesDelayed(_time(p.updatedAt!, s)), style: context.text.bodySmall),
            ),
          AppSpacing.gapLg,
          for (final h in p.holdings) ...[
            _HoldingCard(holding: h, onTap: () => HoldingEditorPage.open(context, holding: h)),
            AppSpacing.gapSm,
          ],
          AppSpacing.gapSm,
          Text(s.portfolioNote, style: context.text.bodySmall),
        ],
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.portfolio});

  final Portfolio portfolio;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final pal = context.palette;
    final p = portfolio;
    const cur = 'IDR';
    final gainColor = p.gain >= 0 ? pal.income : pal.expense;
    final dayColor = p.dayGain >= 0 ? pal.income : pal.expense;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.portfolioValue, style: context.text.bodySmall),
          Text(Money.format(p.value, cur), style: AppTypography.amount(size: 26)),
          AppSpacing.gapXs,
          Text('${_signed(p.gain, cur)} (${_pct(p.gainPct)})',
              style: context.text.titleSmall?.copyWith(color: gainColor, fontWeight: FontWeight.w700)),
          AppSpacing.gapMd,
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.portfolioCost, style: context.text.bodySmall),
                    Text(Money.format(p.cost, cur), style: context.text.titleSmall),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.todayChange, style: context.text.bodySmall),
                    Text(_signed(p.dayGain, cur), style: context.text.titleSmall?.copyWith(color: dayColor)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HoldingCard extends StatelessWidget {
  const _HoldingCard({required this.holding, this.onTap});

  final Holding holding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final pal = context.palette;
    final h = holding;
    final q = h.quote;
    final cur = h.currency;
    final gainColor = h.gain >= 0 ? pal.income : pal.expense;
    final dayPct = q?.dayChangePct;
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBadge(icon: Icons.show_chart_rounded, color: gainColor),
              AppSpacing.gapMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(h.symbol, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    if (q?.name != null)
                      Text(q!.name!, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(Money.format(h.value, cur), style: context.text.titleSmall),
                  Text('${_signed(h.gain, cur)} (${_pct(h.gainPct)})',
                      style: context.text.bodySmall?.copyWith(color: gainColor, fontWeight: FontWeight.w600)),
                ],
              ),
            ],
          ),
          AppSpacing.gapSm,
          Row(
            children: [
              Expanded(
                child: Text(
                  s.lotsAtAvg(_lots(h.lots), Money.format(h.avgPrice, cur)),
                  style: context.text.bodySmall,
                ),
              ),
              if (q == null)
                Text(s.priceUnavailable, style: context.text.bodySmall?.copyWith(color: pal.warning))
              else
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '${s.lastPrice} ${Money.format(q.price, cur)} '),
                    if (dayPct != null)
                      TextSpan(
                        text: _pct(dayPct),
                        style: TextStyle(color: dayPct >= 0 ? pal.income : pal.expense),
                      ),
                  ]),
                  style: context.text.bodySmall,
                ),
            ],
          ),
        ],
      ),
    );
  }

  static String _lots(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
}

/// Add or edit one stock (code, lots, average price per share).
class HoldingEditorPage extends StatefulWidget {
  const HoldingEditorPage({super.key, this.holding});

  final Holding? holding;

  static Future<void> open(BuildContext context, {Holding? holding}) => Navigator.of(context, rootNavigator: true)
      .push(MaterialPageRoute<void>(builder: (_) => HoldingEditorPage(holding: holding)));

  @override
  State<HoldingEditorPage> createState() => _HoldingEditorPageState();
}

class _HoldingEditorPageState extends State<HoldingEditorPage> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _code;
  late final TextEditingController _lots;
  late final TextEditingController _avg;
  late final TextEditingController _notes;
  bool _saving = false;
  bool _deleting = false;
  String? _error;

  bool get _isEdit => widget.holding != null;

  @override
  void initState() {
    super.initState();
    final h = widget.holding;
    _code = TextEditingController(text: h?.symbol ?? '');
    _lots = TextEditingController(text: h == null ? '' : _HoldingCard._lots(h.lots))..addListener(_refresh);
    _avg = TextEditingController(text: h == null ? '' : Money.toInput(h.avgPrice, 'IDR'))..addListener(_refresh);
    _notes = TextEditingController(text: h?.notes ?? '');
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    for (final c in [_code, _lots, _avg, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  double? get _lotValue {
    final v = double.tryParse(_lots.text.trim().replaceAll(',', '.'));
    return v == null || v <= 0 ? null : v;
  }

  Future<void> _save() async {
    final s = context.s;
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final code = _code.text.trim().toUpperCase();
      if (!_isEdit) {
        final q = await InvestmentRepository.lookup(code);
        if (q == null) {
          setState(() => _error = s.stockNotFound(code));
          return;
        }
      }
      await InvestmentRepository.save(
        id: widget.holding?.id,
        symbol: code,
        shares: (_lotValue! * kIdxLot).roundToDouble(),
        avgPrice: Money.parse(_avg.text, 'IDR')!,
        notes: _notes.text,
      );
      if (!mounted) return;
      AppToast.success(context, s.stockSaved);
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final s = context.s;
    final h = widget.holding!;
    final ok = await confirmDialog(
      context,
      title: s.deleteStockQ(h.symbol),
      message: s.deleteStockMsg,
      confirmLabel: s.delete,
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _deleting = true);
    try {
      await InvestmentRepository.delete(h.id);
      if (!mounted) return;
      AppToast.success(context, s.stockDeleted);
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final lots = _lotValue;
    final avg = Money.parse(_avg.text, 'IDR');
    final cost = lots == null || avg == null ? null : lots * kIdxLot * avg;
    return PageScaffold(
      title: _isEdit ? s.editStock : s.addStock,
      actions: [
        if (_isEdit)
          IconButton(
            tooltip: s.delete,
            onPressed: _deleting ? null : _delete,
            icon: Icon(Icons.delete_outline_rounded, color: context.palette.expense),
          ),
      ],
      bottom: LoadingButton(label: s.save, loading: _saving, onPressed: _save),
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _code,
                enabled: !_isEdit,
                textCapitalization: TextCapitalization.characters,
                maxLength: 12,
                decoration: InputDecoration(
                  labelText: s.stockCode,
                  hintText: s.stockCodeHint,
                  prefixIcon: const Icon(Icons.tag_rounded),
                  suffixText: 'IDX',
                ),
                validator: (v) {
                  final t = (v ?? '').trim().toUpperCase();
                  if (t.isEmpty) return s.isRequired(s.stockCode);
                  if (!RegExp(r'^[A-Z0-9]{1,12}$').hasMatch(t)) return s.stockCodeInvalid;
                  return null;
                },
              ),
              AppSpacing.gapMd,
              TextFormField(
                controller: _lots,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: s.lotsLabel,
                  suffixText: s.lotUnit,
                  helperText: lots == null ? s.lotHelp : s.sharesCount((lots * kIdxLot).round()),
                ),
                validator: (_) => _lotValue == null ? s.vAmountInvalid : null,
              ),
              AppSpacing.gapLg,
              TextFormField(
                controller: _avg,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: s.avgPrice, prefixText: 'Rp '),
                validator: (v) {
                  final a = Money.parse(v ?? '', 'IDR');
                  return a == null || a <= 0 ? s.vAmountInvalid : null;
                },
              ),
              if (cost != null) ...[
                AppSpacing.gapSm,
                Text('${s.portfolioCost}: ${Money.format(cost, 'IDR')}', style: context.text.bodySmall),
              ],
              AppSpacing.gapLg,
              TextFormField(
                controller: _notes,
                maxLines: 3,
                minLines: 1,
                maxLength: 500,
                decoration: InputDecoration(hintText: s.notesHint, prefixIcon: const Icon(Icons.notes_rounded)),
              ),
              if (_error != null) ...[
                AppSpacing.gapLg,
                InlineMessage.error(_error!),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
