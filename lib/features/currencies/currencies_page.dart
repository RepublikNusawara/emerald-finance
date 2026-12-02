import 'package:flutter/material.dart';

import '../../core/constants/locale_data.dart';
import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import '../profile/data/profile_controller.dart';
import 'data/fx_repository.dart';

/// Base currency, live & historical rates, converter, manual rates and net
/// worth converted to the base currency.
class CurrenciesPage extends StatefulWidget {
  const CurrenciesPage({super.key});

  @override
  State<CurrenciesPage> createState() => _CurrenciesPageState();
}

class _CurrenciesPageState extends State<CurrenciesPage> {
  final _profile = ProfileController.instance;
  List<FxRate> _rates = const [];
  NetWorthIn? _worth;
  List<ManualRate> _manual = const [];
  List<FxPoint> _history = const [];
  DateTime? _marketDate;
  bool _loading = true;
  bool _syncing = false;
  String? _error;

  // converter
  final _amount = TextEditingController(text: '100');
  String _from = 'USD';
  String _to = 'IDR';
  DateTime _on = DateTime.now();
  ({double amount, double rate, DateTime date, String source})? _result;
  bool _noRate = false;

  String get _base => _profile.profile?.currency ?? 'IDR';

  @override
  void initState() {
    super.initState();
    _to = _base;
    _from = _base == 'USD' ? 'EUR' : 'USD';
    _syncThenLoad();
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _syncThenLoad({bool force = false}) async {
    setState(() => _syncing = true);
    await FxRepository.sync(force: force);
    if (mounted) setState(() => _syncing = false);
    await _load();
  }

  Future<void> _load() async {
    try {
      final quotes = [...kMainCurrencies];
      final r = await Future.wait([
        FxRepository.latest(_base, quotes),
        FxRepository.netWorth(_base),
        FxRepository.manualRates(),
        FxRepository.history(_from, _to, DateTime.now().subtract(const Duration(days: 90))),
        FxRepository.latestMarketDate(),
      ]);
      if (!mounted) return;
      setState(() {
        _rates = r[0] as List<FxRate>;
        _worth = r[1] as NetWorthIn;
        _manual = r[2] as List<ManualRate>;
        _history = r[3] as List<FxPoint>;
        _marketDate = r[4] as DateTime?;
        _error = null;
        _loading = false;
      });
      await _convert();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _convert() async {
    final a = double.tryParse(_amount.text.replaceAll(',', '.').replaceAll(' ', ''));
    if (a == null) return;
    try {
      final r = await FxRepository.convert(a, _from, _to, on: _on);
      if (mounted) {
        setState(() {
          _result = r;
          _noRate = r == null;
        });
      }
    } catch (_) {}
  }

  Future<void> _reloadHistory() async {
    final h = await FxRepository.history(_from, _to, DateTime.now().subtract(const Duration(days: 90)));
    if (mounted) setState(() => _history = h);
  }

  Future<void> _setBase(String c) async {
    try {
      await _profile.save({'currency': c});
      if (!mounted) return;
      setState(() => _to = c);
      await _load();
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    }
  }

  Future<void> _addManual() async {
    final s = context.s;
    String base = _from, quote = _to;
    DateTime date = DateTime.now();
    final rateCtl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(s.addManualRate),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                Expanded(child: _CurrencyDrop(value: base, onChanged: (v) => set(() => base = v))),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Icon(Icons.arrow_forward_rounded)),
                Expanded(child: _CurrencyDrop(value: quote, onChanged: (v) => set(() => quote = v))),
              ]),
              AppSpacing.gapMd,
              TextField(
                controller: rateCtl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: s.manualRateLabel(base, quote)),
              ),
              AppSpacing.gapSm,
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: Text(DateLabels.short(date, s)),
                onTap: () async {
                  final d = await showDatePicker(
                      context: ctx, initialDate: date, firstDate: DateTime(2000), lastDate: DateTime.now());
                  if (d != null) set(() => date = d);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.save)),
          ],
        ),
      ),
    );
    final rate = double.tryParse(rateCtl.text.replaceAll(',', '.'));
    rateCtl.dispose();
    if (ok != true || !mounted) return;
    if (rate == null || rate <= 0 || base == quote) {
      AppToast.error(context, s.invalidRate);
      return;
    }
    try {
      await FxRepository.addManualRate(base: base, quote: quote, rate: rate, date: date);
      await _load();
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    }
  }

  static String _fmtRate(double v) {
    if (v >= 1000) return v.toStringAsFixed(0);
    if (v >= 1) return v.toStringAsFixed(4);
    return v.toStringAsPrecision(4);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final base = _base;
    final w = _worth;

    return PageScaffold(
      title: s.currencies,
      actions: [
        IconButton(
          tooltip: s.updateRates,
          onPressed: _syncing ? null : () => _syncThenLoad(force: true),
          icon: _syncing
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.refresh_rounded),
        ),
      ],
      children: [
        if (_loading)
          const AsyncStateView(loading: true, error: null, onRetry: _noop)
        else if (_error != null)
          AsyncStateView(loading: false, error: _error, onRetry: _load)
        else ...[
          // ---------------------------------------- Base currency
          SelectField<String>(
            key: ValueKey('base-$base'),
            label: s.baseCurrency,
            initialValue: base,
            options: [
              for (final c in LocaleData.currencies)
                SelectOption(value: c.code, label: '${c.code} · ${c.localName(s.code)}', leading: c.symbol),
            ],
            onChanged: _setBase,
          ),
          AppSpacing.gapXs,
          Text(s.baseCurrencyNote, style: context.text.bodySmall),

          // ---------------------------------------- Net worth in base
          if (w != null) ...[
            AppSpacing.gapXl,
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.netWorthIn(base), style: context.text.bodySmall),
                  AppSpacing.gapXs,
                  Text('≈ ${Money.format(w.total, base)}', style: AppTypography.amount(size: 28, color: p.textPrimary)),
                  AppSpacing.gapMd,
                  for (final i in w.items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(children: [
                        Expanded(child: Text(Money.format(i.total, i.currency), style: context.text.bodyMedium)),
                        Text(
                          i.converted == null ? s.noRate : '≈ ${Money.format(i.converted!, base)}',
                          style: context.text.bodySmall?.copyWith(color: i.converted == null ? p.warning : null),
                        ),
                      ]),
                    ),
                  if (w.missing.isNotEmpty) ...[
                    AppSpacing.gapSm,
                    Text(s.missingRatesNote(w.missing.join(', ')), style: context.text.bodySmall?.copyWith(color: p.warning)),
                  ],
                ],
              ),
            ),
          ],

          // ---------------------------------------- Rates
          AppSpacing.gapXl,
          SectionHeader(title: s.exchangeRates),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final r in _rates)
                  ListTile(
                    dense: true,
                    title: Text('1 ${r.currency}'),
                    subtitle: Text(r.rate == null
                        ? s.noRate
                        : '${r.source == 'manual' ? s.manualRate : 'ECB'} · ${DateLabels.short(r.date!, s)}'),
                    trailing: Text(
                      r.rate == null ? '—' : '${_fmtRate(1 / r.rate!)} $base',
                      style: context.text.labelLarge,
                    ),
                  ),
              ],
            ),
          ),
          AppSpacing.gapXs,
          Text(
            _marketDate == null ? s.ratesNotLoaded : s.ratesSourceNote(DateLabels.short(_marketDate!, s)),
            style: context.text.bodySmall,
          ),

          // ---------------------------------------- Converter
          AppSpacing.gapXl,
          SectionHeader(title: s.converter),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: s.amount),
                  onChanged: (_) => _convert(),
                ),
                AppSpacing.gapMd,
                Row(children: [
                  Expanded(child: _CurrencyDrop(value: _from, onChanged: (v) {
                    setState(() => _from = v);
                    _convert();
                    _reloadHistory();
                  })),
                  IconButton(
                    tooltip: s.swap,
                    onPressed: () {
                      setState(() {
                        final t = _from;
                        _from = _to;
                        _to = t;
                      });
                      _convert();
                      _reloadHistory();
                    },
                    icon: const Icon(Icons.swap_horiz_rounded),
                  ),
                  Expanded(child: _CurrencyDrop(value: _to, onChanged: (v) {
                    setState(() => _to = v);
                    _convert();
                    _reloadHistory();
                  })),
                ]),
                AppSpacing.gapSm,
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.history_rounded),
                  title: Text(s.rateOnDate),
                  subtitle: Text(DateLabels.short(_on, s)),
                  onTap: () async {
                    final d = await showDatePicker(
                        context: context, initialDate: _on, firstDate: DateTime(2000), lastDate: DateTime.now());
                    if (d != null) {
                      setState(() => _on = d);
                      _convert();
                    }
                  },
                ),
                const Divider(),
                if (_noRate)
                  Text(s.noRateFor(_from, _to), style: context.text.bodyMedium?.copyWith(color: p.warning))
                else if (_result != null) ...[
                  Text(Money.format(_result!.amount, _to), style: AppTypography.amount(size: 26, color: p.textPrimary)),
                  Text(
                    s.rateUsed(_fmtRate(_result!.rate), _result!.source == 'manual' ? s.manualRate : 'ECB',
                        DateLabels.short(_result!.date, s)),
                    style: context.text.bodySmall,
                  ),
                ],
              ],
            ),
          ),

          // ---------------------------------------- History
          if (_history.length >= 2) ...[
            AppSpacing.gapMd,
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(s.rateHistory(_from, _to), style: context.text.titleSmall),
                  AppSpacing.gapSm,
                  LineChart(
                    labels: [for (final h in _history) '${h.date.day}/${h.date.month}'],
                    tooltipTitles: [for (final h in _history) DateLabels.short(h.date, s)],
                    series: ChartSeries(
                      name: '$_from→$_to',
                      color: context.colors.primary,
                      values: [for (final h in _history) h.rate],
                    ),
                    valueFormat: _fmtRate,
                    axisFormat: _fmtRate,
                    semanticLabel: s.rateHistory(_from, _to),
                  ),
                ],
              ),
            ),
          ],

          // ---------------------------------------- Manual rates
          AppSpacing.gapXl,
          SectionHeader(title: s.manualRates),
          if (_manual.isEmpty)
            AppCard(child: Text(s.noManualRates, style: context.text.bodyMedium))
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final m in _manual)
                    ListTile(
                      dense: true,
                      title: Text('1 ${m.base} = ${_fmtRate(m.rate)} ${m.quote}'),
                      subtitle: Text(DateLabels.short(m.date, s)),
                      trailing: IconButton(
                        tooltip: s.delete,
                        icon: Icon(Icons.delete_outline_rounded, color: p.expense),
                        onPressed: () async {
                          await FxRepository.deleteManualRate(m.id);
                          _load();
                        },
                      ),
                    ),
                ],
              ),
            ),
          AppSpacing.gapSm,
          OutlinedButton.icon(onPressed: _addManual, icon: const Icon(Icons.add_rounded), label: Text(s.addManualRate)),
          AppSpacing.gapSm,
          Text(s.originalAmountsNote, style: context.text.bodySmall),
        ],
      ],
    );
  }

  static void _noop() {}
}

class _CurrencyDrop extends StatelessWidget {
  const _CurrencyDrop({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final codes = {...kMainCurrencies, ...LocaleData.currencies.map((c) => c.code)}.toList();
    return DropdownButtonFormField<String>(
      key: ValueKey(value),
      initialValue: codes.contains(value) ? value : codes.first,
      isExpanded: true,
      items: [for (final c in codes) DropdownMenuItem(value: c, child: Text(c))],
      onChanged: (v) => v == null ? null : onChanged(v),
    );
  }
}
