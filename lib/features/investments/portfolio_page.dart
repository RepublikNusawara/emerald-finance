import 'package:flutter/material.dart';

import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import '../accounts/account_detail_page.dart';
import '../accounts/account_editor_sheet.dart';
import '../finance/data/finance_events.dart';
import '../finance/data/finance_store.dart';
import '../finance/data/models.dart';
import 'data/investment_repository.dart';

String _pct(double v) => '${v >= 0 ? '+' : ''}${v.toStringAsFixed(2)}%';
String _signed(double v, String cur) => '${v >= 0 ? '+' : '−'}${Money.format(v.abs(), cur)}';
String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
String _time(DateTime t, S s) {
  final hm = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  final now = DateTime.now();
  final today = t.year == now.year && t.month == now.month && t.day == now.day;
  return today ? hm : '${DateLabels.short(t, s)} $hm';
}

/// Loads a portfolio (all holdings, or one account's) and keeps it fresh.
mixin _PortfolioLoader<T extends StatefulWidget> on State<T> {
  Portfolio? portfolio;
  String? error;
  bool loading = true;
  bool refreshing = false;

  String? get accountId => null;

  /// Whether the first load asks the server for fresh prices.
  bool get refreshOnOpen => true;

  @override
  void initState() {
    super.initState();
    FinanceEvents.instance.addListener(_reload);
    load(refresh: refreshOnOpen);
  }

  @override
  void dispose() {
    FinanceEvents.instance.removeListener(_reload);
    super.dispose();
  }

  void _reload() => load(refresh: false);

  Future<void> load({bool refresh = true, bool force = false}) async {
    if (force) setState(() => refreshing = true);
    try {
      final p = await InvestmentRepository.load(refresh: refresh, force: force, accountId: accountId);
      if (mounted) {
        setState(() {
          portfolio = p;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
          refreshing = false;
        });
      }
    }
  }
}

/// Stock portfolio across all exchanges and accounts.
class PortfolioPage extends StatefulWidget {
  const PortfolioPage({super.key});

  @override
  State<PortfolioPage> createState() => _PortfolioPageState();
}

class _PortfolioPageState extends State<PortfolioPage> with _PortfolioLoader<PortfolioPage> {
  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = portfolio;
    return PageScaffold(
      title: s.portfolio,
      actions: [
        IconButton(
          tooltip: s.refreshPrices,
          onPressed: refreshing || p == null ? null : () => load(force: true),
          icon: refreshing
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
          AsyncStateView(loading: loading, error: error, onRetry: load)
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
          for (final cur in p.currencies) ...[
            PortfolioSummary(portfolio: p, currency: cur),
            AppSpacing.gapSm,
          ],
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
            HoldingCard(
              holding: h,
              showAccount: true,
              onTap: h.exchange == StockExchange.gold
                  ? (h.accountId == null ? null : () => AccountDetailPage.open(context, h.accountId!))
                  : () => HoldingEditorPage.open(context, holding: h),
            ),
            AppSpacing.gapSm,
          ],
          AppSpacing.gapSm,
          Text(s.portfolioNote, style: context.text.bodySmall),
        ],
      ],
    );
  }
}

/// Stocks of one investment account, shown on the account page.
class AccountHoldingsSection extends StatefulWidget {
  const AccountHoldingsSection({super.key, required this.account});

  final Account account;

  @override
  State<AccountHoldingsSection> createState() => _AccountHoldingsSectionState();
}

class _AccountHoldingsSectionState extends State<AccountHoldingsSection>
    with _PortfolioLoader<AccountHoldingsSection> {
  @override
  String? get accountId => widget.account.id;

  bool get _isGold => widget.account.type == AccountType.gold;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final a = widget.account;
    final p = portfolio;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isGold)
          SectionHeader(
            title: s.goldInAccount,
            actionLabel: s.editGold,
            onAction: () => AccountEditorSheet.show(context, account: a),
          )
        else
          SectionHeader(
            title: s.stocksInAccount,
            actionLabel: s.addStock,
            onAction: a.isArchived ? null : () => HoldingEditorPage.open(context, account: a),
          ),
        if (p == null)
          AsyncStateView(loading: loading, error: error, onRetry: load)
        else ...[
          if (p.holdings.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: Text(_isGold ? s.goldSpotNote : s.noStocksInAccount, style: context.text.bodySmall),
            )
          else ...[
            for (final h in p.holdings) ...[
              HoldingCard(
                holding: h,
                onTap: _isGold
                    ? () => AccountEditorSheet.show(context, account: a)
                    : () => HoldingEditorPage.open(context, holding: h),
              ),
              AppSpacing.gapSm,
            ],
            if (p.updatedAt != null)
              Text(s.pricesDelayed(_time(p.updatedAt!, s)), style: context.text.bodySmall),
            if (_isGold) Text(s.goldSpotNote, style: context.text.bodySmall),
          ],
        ],
      ],
    );
  }

}

/// Stock totals shown inside an investment account's balance card
/// (white text on the dark card): stocks, invested, P/L and cash.
class InvestmentBalanceStats extends StatefulWidget {
  const InvestmentBalanceStats({super.key, required this.account});

  final Account account;

  @override
  State<InvestmentBalanceStats> createState() => _InvestmentBalanceStatsState();
}

class _InvestmentBalanceStatsState extends State<InvestmentBalanceStats>
    with _PortfolioLoader<InvestmentBalanceStats> {
  @override
  String? get accountId => widget.account.id;

  // The stocks section on the same page refreshes prices.
  @override
  bool get refreshOnOpen => false;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final a = widget.account;
    final cur = a.currency;
    final p = portfolio;
    final has = p != null && p.holdings.isNotEmpty;
    final gain = has ? p.gain(cur) : 0.0;
    const white = Color(0xFFFFFFFF);
    final dim = white.faded(0.65);
    final gainColor = gain >= 0 ? const Color(0xFF6EE7B7) : const Color(0xFFFCA5A5);

    Widget cell(String k, String v, {Color? color}) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(k, style: context.text.labelSmall?.copyWith(color: dim)),
            const SizedBox(height: 2),
            Text(v, style: context.text.titleSmall?.copyWith(color: color ?? white, fontWeight: FontWeight.w700)),
          ],
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(color: white.faded(0.15), height: AppSpacing.xl),
        Row(
          children: [
            Expanded(
              child: cell(a.type == AccountType.gold ? s.totalGold : s.totalStocks,
                  Money.format(a.holdingsValue, cur)),
            ),
            Expanded(child: cell(s.cashLabel, Money.format(a.cashBalance, cur))),
          ],
        ),
        if (has) ...[
          AppSpacing.gapMd,
          Row(
            children: [
              Expanded(child: cell(s.portfolioCost, Money.format(p.cost(cur), cur))),
              Expanded(
                child: cell(
                  s.portfolioGain,
                  '${_signed(gain, cur)} (${_pct(p.gainPct(cur))})',
                  color: gainColor,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class PortfolioSummary extends StatelessWidget {
  const PortfolioSummary({super.key, required this.portfolio, required this.currency});

  final Portfolio portfolio;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final pal = context.palette;
    final p = portfolio;
    final cur = currency;
    final gainColor = p.gain(cur) >= 0 ? pal.income : pal.expense;
    final dayColor = p.dayGain(cur) >= 0 ? pal.income : pal.expense;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${s.portfolioValue} · $cur', style: context.text.bodySmall),
          Text(Money.format(p.value(cur), cur), style: AppTypography.amount(size: 26)),
          AppSpacing.gapXs,
          Text('${_signed(p.gain(cur), cur)} (${_pct(p.gainPct(cur))})',
              style: context.text.titleSmall?.copyWith(color: gainColor, fontWeight: FontWeight.w700)),
          AppSpacing.gapMd,
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.portfolioCost, style: context.text.bodySmall),
                    Text(Money.format(p.cost(cur), cur), style: context.text.titleSmall),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.todayChange, style: context.text.bodySmall),
                    Text(_signed(p.dayGain(cur), cur), style: context.text.titleSmall?.copyWith(color: dayColor)),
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

class HoldingCard extends StatelessWidget {
  const HoldingCard({super.key, required this.holding, this.onTap, this.showAccount = false});

  final Holding holding;
  final VoidCallback? onTap;
  final bool showAccount;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final pal = context.palette;
    final h = holding;
    final q = h.quote;
    final cur = h.currency;
    final gainColor = h.gain >= 0 ? pal.income : pal.expense;
    final dayPct = q?.dayChangePct;
    final gold = h.exchange == StockExchange.gold;
    final account = showAccount ? FinanceStore.instance.account(h.accountId)?.name : null;
    final sub = [
      s.exchangeName(h.exchange.db),
      if (account != null) account,
    ].join(' · ');
    final title = gold ? (account ?? s.accGold) : h.symbol;
    final name = gold ? null : q?.name;
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBadge(icon: gold ? Icons.workspace_premium_outlined : Icons.show_chart_rounded, color: gainColor),
              AppSpacing.gapMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    Text(name ?? sub, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (name != null)
                      Text(sub, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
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
                  gold
                      ? '${_num(h.units)} ${s.gramUnit} (${(h.units / 31.1034768).toStringAsFixed(3)} ${s.ozUnit})'
                          ' · avg ${Money.format(h.avgPrice, cur)}/${s.gramUnit}'
                      : s.unitsAtAvg(_num(h.units), h.exchange.usesLots ? s.lotUnit : s.shareUnit,
                          Money.format(h.avgPrice, cur)),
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
}

/// Add or edit one stock: exchange, account, code, amount and average price.
class HoldingEditorPage extends StatefulWidget {
  const HoldingEditorPage({super.key, this.holding, this.account});

  final Holding? holding;

  /// Pre-selected investment account (when opened from its page).
  final Account? account;

  static Future<void> open(BuildContext context, {Holding? holding, Account? account}) =>
      Navigator.of(context, rootNavigator: true)
          .push(MaterialPageRoute<void>(builder: (_) => HoldingEditorPage(holding: holding, account: account)));

  @override
  State<HoldingEditorPage> createState() => _HoldingEditorPageState();
}

class _HoldingEditorPageState extends State<HoldingEditorPage> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _code;
  late final TextEditingController _units;
  late final TextEditingController _avg;
  late final TextEditingController _total;
  late final TextEditingController _notes;

  /// Enter the total amount invested instead of the average price.
  bool _byTotal = true;
  late StockExchange _exchange;
  String? _accountId;
  bool _saving = false;
  bool _deleting = false;
  String? _error;

  bool get _isEdit => widget.holding != null;

  @override
  void initState() {
    super.initState();
    final h = widget.holding;
    final a = widget.account;
    _exchange = h?.exchange ?? StockExchange.parse(a?.exchange) ?? _exchangeFor(a?.currency) ?? StockExchange.idx;
    _accountId = h?.accountId ?? a?.id;
    _code = TextEditingController(text: h?.symbol ?? '');
    _units = TextEditingController(text: h == null ? '' : _num(h.units))..addListener(_refresh);
    _avg = TextEditingController(text: h == null ? '' : Money.toInput(h.avgPrice, h.currency))..addListener(_refresh);
    _total = TextEditingController(text: h == null ? '' : Money.toInput(h.cost, h.currency))..addListener(_refresh);
    _notes = TextEditingController(text: h?.notes ?? '');
  }

  /// Average price with up to 2 decimals (a total rarely divides evenly).
  String _fmtAvg(double v) {
    final whole = Money.format(v, _cur);
    if (v == v.roundToDouble() || _cur != 'IDR') return whole;
    return '$whole (${v.toStringAsFixed(2)})';
  }

  static StockExchange? _exchangeFor(String? currency) {
    for (final e in StockExchange.stocks) {
      if (e.currency == currency) return e;
    }
    return null;
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    for (final c in [_code, _units, _avg, _total, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _cur => _exchange.currency;

  /// Investment accounts that can hold stocks of the chosen exchange.
  List<Account> get _accounts => [
        for (final a in FinanceStore.instance.accounts)
          if (a.type == AccountType.investment &&
              (!a.isArchived || a.id == _accountId) &&
              a.currency == _cur &&
              (a.exchange == null || a.exchange == _exchange.db))
            a,
      ];

  double? get _unitValue {
    final v = double.tryParse(_units.text.trim().replaceAll(',', '.'));
    return v == null || v <= 0 ? null : v;
  }

  /// Average price per share from the chosen input.
  double? get _avgValue {
    if (!_byTotal) return Money.parse(_avg.text, _cur);
    final total = Money.parse(_total.text, _cur);
    final units = _unitValue;
    if (total == null || units == null) return null;
    return total / (units * _exchange.lot);
  }

  void _setExchange(StockExchange e) => setState(() {
        _exchange = e;
        if (!_accounts.any((a) => a.id == _accountId)) _accountId = null;
      });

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
        final q = await InvestmentRepository.lookup(_exchange, code);
        if (q == null) {
          setState(() => _error = s.stockNotFound(code, s.exchangeName(_exchange.db)));
          return;
        }
      }
      await InvestmentRepository.save(
        id: widget.holding?.id,
        exchange: _exchange,
        symbol: code,
        accountId: _accountId,
        shares: _unitValue! * _exchange.lot,
        avgPrice: _avgValue!,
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
    final p = context.palette;
    final units = _unitValue;
    final avg = _avgValue;
    final cost = units == null || avg == null ? null : units * _exchange.lot * avg;
    final lockedExchange = _isEdit || StockExchange.parse(widget.account?.exchange) != null;
    final accounts = _accounts;
    return PageScaffold(
      title: _isEdit ? s.editStock : s.addStock,
      actions: [
        if (_isEdit)
          IconButton(
            tooltip: s.delete,
            onPressed: _deleting ? null : _delete,
            icon: Icon(Icons.delete_outline_rounded, color: p.expense),
          ),
      ],
      bottom: LoadingButton(label: s.save, loading: _saving, onPressed: _save),
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.exchangeLabel, style: context.text.labelMedium),
              AppSpacing.gapSm,
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final e in StockExchange.stocks)
                    if (!lockedExchange || e == _exchange)
                      ChoiceChip(
                        label: Text(s.exchangeName(e.db)),
                        selected: _exchange == e,
                        showCheckmark: false,
                        onSelected: lockedExchange ? null : (_) => _setExchange(e),
                        shape: StadiumBorder(side: BorderSide(color: p.border)),
                      ),
                ],
              ),
              AppSpacing.gapLg,
              SelectField<String>(
                key: ValueKey('acc-${_exchange.db}-$_accountId'),
                label: s.accountLabel,
                initialValue: _accountId ?? '',
                options: [
                  SelectOption(value: '', label: s.noAccount),
                  for (final a in accounts) SelectOption(value: a.id, label: a.name),
                ],
                onChanged: (v) => setState(() => _accountId = v.isEmpty ? null : v),
              ),
              AppSpacing.gapLg,
              TextFormField(
                controller: _code,
                enabled: !_isEdit,
                textCapitalization: TextCapitalization.characters,
                maxLength: 12,
                decoration: InputDecoration(
                  labelText: s.stockCode,
                  hintText: s.stockCodeHintFor(_exchange.db),
                  prefixIcon: const Icon(Icons.tag_rounded),
                  suffixText: _exchange.db,
                ),
                validator: (v) {
                  final t = (v ?? '').trim().toUpperCase();
                  if (t.isEmpty) return s.isRequired(s.stockCode);
                  if (!RegExp(r'^[A-Z0-9][A-Z0-9.\-]{0,11}$').hasMatch(t)) return s.stockCodeInvalid;
                  return null;
                },
              ),
              AppSpacing.gapMd,
              TextFormField(
                controller: _units,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: _exchange.usesLots ? s.lotsLabel : s.sharesLabel,
                  suffixText: _exchange.usesLots ? s.lotUnit : s.shareUnit,
                  helperText: !_exchange.usesLots
                      ? null
                      : (units == null ? s.lotHelp : s.sharesCount((units * _exchange.lot).round())),
                ),
                validator: (_) => _unitValue == null ? s.vAmountInvalid : null,
              ),
              AppSpacing.gapLg,
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: true, label: Text(s.byTotalCost)),
                  ButtonSegment(value: false, label: Text(s.byAvgPrice)),
                ],
                selected: {_byTotal},
                showSelectedIcon: false,
                onSelectionChanged: (v) => setState(() => _byTotal = v.first),
              ),
              AppSpacing.gapMd,
              if (_byTotal)
                TextFormField(
                  key: const ValueKey('total'),
                  controller: _total,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: s.totalCostLabel,
                    suffixText: _cur,
                    helperText: s.totalCostHelp,
                  ),
                  validator: (v) {
                    final a = Money.parse(v ?? '', _cur);
                    return a == null || a <= 0 ? s.vAmountInvalid : null;
                  },
                )
              else
                TextFormField(
                  key: const ValueKey('avg'),
                  controller: _avg,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: s.avgPrice, suffixText: _cur),
                  validator: (v) {
                    final a = Money.parse(v ?? '', _cur);
                    return a == null || a <= 0 ? s.vAmountInvalid : null;
                  },
                ),
              OperatorRow(targetOf: () => _byTotal ? _total : _avg),
              if (cost != null && avg != null) ...[
                AppSpacing.gapSm,
                Text(
                  _byTotal
                      ? '${s.avgPrice}: ${_fmtAvg(avg)}'
                      : '${s.portfolioCost}: ${Money.format(cost, _cur)}',
                  style: context.text.bodySmall,
                ),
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
