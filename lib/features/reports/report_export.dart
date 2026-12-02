import 'dart:convert';
import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/constants/app_info.dart';
import '../../core/finance/money.dart';
import '../../core/i18n/strings.dart';
import '../finance/data/models.dart';
import '../finance/ui/finance_visuals.dart';
import 'data/report_models.dart';

/// Builds CSV, Excel and PDF files from a server report plus the matching
/// transaction rows. Totals come from the report RPC, never recomputed here.
class ReportExport {
  ReportExport({required this.report, required this.transactions, required this.s, required this.title});

  final FinancialReport report;
  final List<Txn> transactions;
  final S s;
  final String title;

  String get _cur => report.currency;
  int get _dec => Money.decimalsFor(_cur);

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String get baseName =>
      'nusfin-report-${_cur.toLowerCase()}-${_iso(report.from)}_${_iso(report.to)}';

  /// Plain, locale-independent number: 1,234,567.89
  String _num(double v) {
    final neg = v < 0;
    final fixed = v.abs().toStringAsFixed(_dec);
    final parts = fixed.split('.');
    final digits = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    final dec = parts.length > 1 ? '.${parts[1]}' : '';
    return '${neg ? '-' : ''}$buf$dec';
  }

  String _money(double v) => '$_cur ${_num(v)}';
  String _raw(double v) => v.toStringAsFixed(_dec);

  String _typeName(TxnType t) => switch (t) {
        TxnType.income => s.income,
        TxnType.expense => s.expense,
        TxnType.transfer => s.transfer,
      };

  String _category(Txn t) => t.category == null
      ? (t.type == TxnType.transfer ? '' : s.uncategorized)
      : FinanceVisuals.categoryName(s, slug: t.category!.slug, name: t.category!.name);

  String _catName(ReportCategory c) =>
      c.categoryId == null ? s.uncategorized : FinanceVisuals.categoryName(s, slug: c.slug, name: c.name);

  /// Signed from the user's point of view; transfers are neutral.
  double _signed(Txn t) => switch (t.type) {
        TxnType.income => t.amount,
        TxnType.expense => -t.amount,
        TxnType.transfer => t.amount,
      };

  List<(String, String)> get _meta => [
        (s.reportLabel, title),
        (s.period, '${_iso(report.from)} – ${_iso(report.to)}'),
        (s.currency, _cur),
        (s.generatedOn, '${_iso(report.generatedAt)} ${report.generatedAt.hour.toString().padLeft(2, '0')}:${report.generatedAt.minute.toString().padLeft(2, '0')}'),
      ];

  List<(String, String)> get _summary => [
        (s.totalIncome, _money(report.income)),
        (s.totalExpenses, _money(report.expense)),
        (s.netCashFlow, _money(report.net)),
        (s.savingsRate, report.savingsRate == null ? '—' : '${report.savingsRate!.toStringAsFixed(1)}%'),
        (s.transactionsCount, '${report.transactionCount}'),
        (s.transfersExcluded, '${report.transferCount}'),
        (s.netWorth, _money(report.netWorth)),
      ];

  // ------------------------------------------------------------------ CSV
  Uint8List csv() {
    String q(Object? v) {
      final t = '${v ?? ''}';
      return RegExp(r'[",\n\r]').hasMatch(t) ? '"${t.replaceAll('"', '""')}"' : t;
    }

    final b = StringBuffer('﻿'); // BOM so Excel reads UTF-8
    for (final (k, v) in _meta) {
      b.writeln('${q(k)},${q(v)}');
    }
    for (final (k, v) in _summary) {
      b.writeln('${q(k)},${q(v)}');
    }
    b.writeln();
    b.writeln([
      s.date, s.type, s.category, s.description, s.merchant, s.account, s.toAccount, s.amount, s.currency, s.notes,
    ].map(q).join(','));
    for (final t in transactions) {
      b.writeln([
        _iso(t.date),
        _typeName(t.type),
        _category(t),
        t.description ?? '',
        t.merchant ?? '',
        t.account?.name ?? '',
        t.toAccount?.name ?? '',
        _raw(_signed(t)),
        t.currency,
        t.notes ?? '',
      ].map(q).join(','));
    }
    return Uint8List.fromList(utf8.encode(b.toString()));
  }

  // ------------------------------------------------------------------ Excel
  Uint8List xlsx() {
    final book = xl.Excel.createExcel();
    final first = book.getDefaultSheet() ?? 'Sheet1';
    book.rename(first, s.summary);

    xl.CellValue t(String v) => xl.TextCellValue(v);
    xl.CellValue n(double v) => xl.DoubleCellValue(double.parse(_raw(v)));

    final sum = book[s.summary];
    for (final (k, v) in _meta) {
      sum.appendRow([t(k), t(v)]);
    }
    sum.appendRow([]);
    sum.appendRow([t(s.totalIncome), n(report.income)]);
    sum.appendRow([t(s.totalExpenses), n(report.expense)]);
    sum.appendRow([t(s.netCashFlow), n(report.net)]);
    sum.appendRow([t(s.savingsRate), report.savingsRate == null ? t('—') : n(report.savingsRate!)]);
    sum.appendRow([t(s.transactionsCount), xl.IntCellValue(report.transactionCount)]);
    sum.appendRow([t(s.transfersExcluded), xl.IntCellValue(report.transferCount)]);
    sum.appendRow([]);
    sum.appendRow([t(s.accountBalances), t(s.balance)]);
    for (final a in report.accounts) {
      sum.appendRow([t(a.name), n(a.balance)]);
    }
    sum.appendRow([t(s.owedToYou), n(report.netWorthOwedToMe)]);
    sum.appendRow([t(s.youOwe), n(-report.netWorthIOwe)]);
    sum.appendRow([t(s.netWorth), n(report.netWorth)]);

    final cats = book[s.categories];
    cats.appendRow([t(s.expenseDistribution), t(s.amount), t(s.shareLabel)]);
    for (final c in report.expenseByCategory) {
      cats.appendRow([t(_catName(c)), n(c.total), n(report.expense == 0 ? 0 : c.total / report.expense * 100)]);
    }
    cats.appendRow([]);
    cats.appendRow([t(s.incomeDistribution), t(s.amount), t(s.shareLabel)]);
    for (final c in report.incomeByCategory) {
      cats.appendRow([t(_catName(c)), n(c.total), n(report.income == 0 ? 0 : c.total / report.income * 100)]);
    }

    final flow = book[s.cashFlow];
    flow.appendRow([t(s.periodStart), t(s.periodEnd), t(s.income), t(s.expense), t(s.netCashFlow), t(s.cumulative)]);
    for (final r in report.series) {
      flow.appendRow([t(_iso(r.start)), t(_iso(r.end)), n(r.income), n(r.expense), n(r.net), n(r.cumulative)]);
    }

    final tx = book[s.transactions];
    tx.appendRow([
      t(s.date), t(s.type), t(s.category), t(s.description), t(s.merchant), t(s.account), t(s.toAccount),
      t(s.amount), t(s.currency), t(s.notes),
    ]);
    for (final x in transactions) {
      tx.appendRow([
        t(_iso(x.date)),
        t(_typeName(x.type)),
        t(_category(x)),
        t(x.description ?? ''),
        t(x.merchant ?? ''),
        t(x.account?.name ?? ''),
        t(x.toAccount?.name ?? ''),
        n(_signed(x)),
        t(x.currency),
        t(x.notes ?? ''),
      ]);
    }
    return Uint8List.fromList(book.encode() ?? const []);
  }

  // ------------------------------------------------------------------ PDF
  /// Built-in PDF fonts cover Latin-1 only; replace anything else.
  static String _safe(String v) => String.fromCharCodes(v.runes.map((r) => r < 256 ? r : 0x3F));

  Future<Uint8List> pdf() async {
    final doc = pw.Document(title: _safe(title), author: AppInfo.name);
    final green = PdfColor.fromInt(0xFF059669);
    final grey = PdfColor.fromInt(0xFF6B7280);
    pw.Widget h(String v) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
          child: pw.Text(_safe(v), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        );
    pw.Widget table(List<String> headers, List<List<String>> rows, {Set<int> right = const {}}) =>
        pw.TableHelper.fromTextArray(
          headers: [for (final x in headers) _safe(x)],
          data: [for (final r in rows) [for (final c in r) _safe(c)]],
          headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
          headerDecoration: pw.BoxDecoration(color: green),
          cellStyle: const pw.TextStyle(fontSize: 8.5),
          cellAlignments: {for (final i in right) i: pw.Alignment.centerRight},
          border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
          cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        );
    String pct(double part, double whole) => whole == 0 ? '0%' : '${(part / whole * 100).toStringAsFixed(1)}%';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('${AppInfo.name} · ${ctx.pageNumber}/${ctx.pagesCount}',
              style: pw.TextStyle(fontSize: 8, color: grey)),
        ),
        build: (ctx) => [
          pw.Text(AppInfo.name, style: pw.TextStyle(fontSize: 11, color: green, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text(_safe(title), style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          for (final (k, v) in _meta.skip(1))
            pw.Text(_safe('$k: $v'), style: pw.TextStyle(fontSize: 9.5, color: grey)),
          h(s.summary),
          table([s.metric, s.amount], [for (final (k, v) in _summary) [k, v]], right: {1}),
          if (report.expenseByCategory.isNotEmpty) ...[
            h(s.expenseDistribution),
            table(
              [s.category, s.transactionsCount, s.amount, s.shareLabel],
              [
                for (final c in report.expenseByCategory)
                  [_catName(c), '${c.count}', _money(c.total), pct(c.total, report.expense)],
              ],
              right: {1, 2, 3},
            ),
          ],
          if (report.incomeByCategory.isNotEmpty) ...[
            h(s.incomeDistribution),
            table(
              [s.category, s.transactionsCount, s.amount, s.shareLabel],
              [
                for (final c in report.incomeByCategory)
                  [_catName(c), '${c.count}', _money(c.total), pct(c.total, report.income)],
              ],
              right: {1, 2, 3},
            ),
          ],
          h(s.cashFlow),
          table(
            [s.period, s.income, s.expense, s.netCashFlow, s.cumulative],
            [
              for (final r in report.series)
                [
                  r.start == r.end ? _iso(r.start) : '${_iso(r.start)} – ${_iso(r.end)}',
                  _num(r.income),
                  _num(r.expense),
                  _num(r.net),
                  _num(r.cumulative),
                ],
            ],
            right: {1, 2, 3, 4},
          ),
          h(s.accountBalances),
          table(
            [s.account, s.balance],
            [
              for (final a in report.accounts) [a.name, _money(a.balance)],
              [s.owedToYou, _money(report.netWorthOwedToMe)],
              [s.youOwe, _money(-report.netWorthIOwe)],
              [s.netWorth, _money(report.netWorth)],
            ],
            right: {1},
          ),
          h('${s.transactions} (${transactions.length})'),
          if (transactions.isEmpty)
            pw.Text(_safe(s.noTransactionsYet), style: pw.TextStyle(fontSize: 9, color: grey))
          else
            table(
              [s.date, s.type, s.category, s.description, s.account, s.amount],
              [
                for (final x in transactions)
                  [
                    _iso(x.date),
                    _typeName(x.type),
                    _category(x),
                    [x.description, x.merchant].whereType<String>().where((v) => v.isNotEmpty).join(' · '),
                    x.type == TxnType.transfer
                        ? '${x.account?.name ?? ''} -> ${x.toAccount?.name ?? ''}'
                        : (x.account?.name ?? ''),
                    _num(_signed(x)),
                  ],
              ],
              right: {5},
            ),
          pw.SizedBox(height: 10),
          pw.Text(_safe(s.reportRulesNote), style: pw.TextStyle(fontSize: 8, color: grey)),
        ],
      ),
    );
    return doc.save();
  }
}
