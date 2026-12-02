import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/finance/money.dart';
import '../../core/i18n/locale_controller.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/date_labels.dart';
import '../../shared/widgets/widgets.dart';
import '../assistant/data/ai_repository.dart';
import '../finance/data/finance_repository.dart';
import '../finance/data/finance_store.dart';
import '../finance/data/models.dart';
import '../finance/ui/finance_visuals.dart';

/// What the user confirmed on the scan screen. Nothing is saved yet: the
/// expense form is filled in and the user still has to press Save.
class ScanOutcome {
  const ScanOutcome({required this.attachmentPath, this.scan});
  final String attachmentPath;
  final ReceiptScan? scan;
}

/// Take or pick a receipt, read it with AI (when connected), review the
/// result, then hand it to the expense form.
class ReceiptScanPage extends StatefulWidget {
  const ReceiptScanPage({super.key});

  static Future<ScanOutcome?> open(BuildContext context) => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<ScanOutcome>(builder: (_) => const ReceiptScanPage()),
      );

  @override
  State<ReceiptScanPage> createState() => _ReceiptScanPageState();
}

class _ReceiptScanPageState extends State<ReceiptScanPage> {
  bool? _connected;
  Uint8List? _bytes;
  String _ext = 'jpg';
  String? _path;
  bool _busy = false;
  String? _error;
  ReceiptScan? _scan;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    AiRepository.isConnected(refresh: true).then((v) {
      if (mounted) setState(() => _connected = v);
    });
  }

  @override
  void dispose() {
    // Uploaded but never used: clean up.
    if (_path != null && !_done) FinanceRepository.removeAttachment(_path!);
    super.dispose();
  }

  Future<void> _pick(ImageSource? source) async {
    try {
      Uint8List? bytes;
      String ext = 'jpg';
      if (source == null) {
        final r = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
          withData: true,
        );
        final f = r?.files.single;
        if (f == null || f.bytes == null) return;
        bytes = f.bytes;
        ext = (f.extension ?? 'jpg').toLowerCase();
      } else {
        final x = await ImagePicker().pickImage(source: source, maxWidth: 2000, maxHeight: 2000, imageQuality: 85);
        if (x == null) return;
        bytes = await x.readAsBytes();
        final n = x.name.toLowerCase();
        ext = n.contains('.') ? n.split('.').last : 'jpg';
      }
      if (bytes!.lengthInBytes > 8 * 1024 * 1024) {
        if (mounted) AppToast.error(context, context.s.attachmentTooLarge);
        return;
      }
      if (_path != null) await FinanceRepository.removeAttachment(_path!);
      setState(() {
        _bytes = bytes;
        _ext = ext == 'jpeg' ? 'jpg' : ext;
        _path = null;
        _scan = null;
        _error = null;
      });
      await _upload();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _upload() async {
    setState(() => _busy = true);
    try {
      _path = await FinanceRepository.uploadAttachment(_bytes!, extension: _ext);
      if (_connected == true) await _read();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _read() async {
    final cats = [for (final c in FinanceStore.instance.categoriesFor(TxnType.expense)) c.slug ?? c.name];
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await AiRepository.scanReceipt(_path!, categories: cats);
      if (mounted) setState(() => _scan = r);
    } on AiNotConnected {
      if (mounted) setState(() => _connected = false);
    } catch (e) {
      if (mounted) setState(() => _error = '${context.s.scanFailed}: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _use() {
    _done = true;
    Navigator.of(context).pop(ScanOutcome(attachmentPath: _path!, scan: _scan));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final scan = _scan;

    return PageScaffold(
      title: s.scanReceipt,
      bottom: _path == null
          ? null
          : FilledButton.icon(
              onPressed: _busy ? null : _use,
              icon: const Icon(Icons.check_rounded),
              label: Text(scan == null ? s.attachWithoutScan : s.useTheseDetails),
            ),
      children: [
        if (_connected == false)
          InlineMessage.info(s.aiNotConnectedScan)
        else if (_connected == true)
          InlineMessage.info(s.scanReviewNote),
        AppSpacing.gapLg,
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            if (!kIsWeb)
              FilledButton.tonalIcon(
                onPressed: _busy ? null : () => _pick(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(s.takePhoto),
              ),
            FilledButton.tonalIcon(
              onPressed: _busy ? null : () => _pick(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(s.chooseImage),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _pick(null),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: Text(s.chooseFile),
            ),
          ],
        ),
        if (_bytes != null) ...[
          AppSpacing.gapLg,
          AppCard(
            padding: EdgeInsets.zero,
            child: ClipRRect(
              borderRadius: AppRadius.lgAll,
              child: _ext == 'pdf'
                  ? SizedBox(height: 120, child: Center(child: Icon(Icons.picture_as_pdf_rounded, size: 48, color: p.expense)))
                  : Image.memory(_bytes!, height: 240, width: double.infinity, fit: BoxFit.contain),
            ),
          ),
        ],
        if (_busy) ...[
          AppSpacing.gapLg,
          Row(children: [
            const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            AppSpacing.gapMd,
            Text(_path == null ? s.uploading : s.readingReceipt),
          ]),
        ],
        if (_error != null) ...[
          AppSpacing.gapLg,
          InlineMessage.error(_error!),
          if (_path != null && _connected == true)
            TextButton(onPressed: _read, child: Text(s.tryAgain)),
        ],
        if (scan != null) ...[
          AppSpacing.gapXl,
          SectionHeader(title: s.scanResult),
          MenuGroup(children: [
            MenuTile(icon: Icons.storefront_outlined, title: s.merchant, subtitle: scan.merchant ?? '—'),
            MenuTile(
              icon: Icons.calendar_today_outlined,
              title: s.date,
              subtitle: scan.date == null ? '—' : DateLabels.short(scan.date!, s),
            ),
            MenuTile(
              icon: Icons.payments_outlined,
              title: s.totalAmount,
              subtitle: scan.total == null
                  ? '—'
                  : (scan.currency == null ? '${scan.total}' : Money.format(scan.total!, scan.currency!)),
            ),
            MenuTile(icon: Icons.currency_exchange_rounded, title: s.currency, subtitle: scan.currency ?? '—'),
            if (scan.tax != null)
              MenuTile(
                icon: Icons.receipt_outlined,
                title: s.tax,
                subtitle: scan.currency == null ? '${scan.tax}' : Money.format(scan.tax!, scan.currency!),
              ),
            MenuTile(
              icon: Icons.category_outlined,
              title: s.suggestedCategory,
              subtitle: scan.categorySlug == null
                  ? '—'
                  : FinanceVisuals.categoryName(s, slug: scan.categorySlug, name: scan.categorySlug),
            ),
          ]),
          if (scan.items.isNotEmpty) ...[
            AppSpacing.gapLg,
            SectionHeader(title: s.receiptItems),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final i in scan.items)
                    ListTile(
                      dense: true,
                      title: Text(i.name),
                      leading: i.quantity == null ? null : Text('${i.quantity!.toStringAsFixed(i.quantity! % 1 == 0 ? 0 : 2)}×'),
                      trailing: i.price == null ? null : Text('${i.price}'),
                    ),
                ],
              ),
            ),
          ],
          AppSpacing.gapSm,
          Text(
            scan.confidence == 'low' ? s.scanLowConfidence : s.scanConfirmNote,
            style: context.text.bodySmall?.copyWith(color: scan.confidence == 'low' ? p.warning : null),
          ),
        ],
      ],
    );
  }
}
