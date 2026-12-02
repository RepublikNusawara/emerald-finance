import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/i18n/locale_controller.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import '../data/finance_repository.dart';

/// A receipt / attachment chosen in a form (not uploaded yet).
class PickedAttachment {
  const PickedAttachment(this.bytes, this.extension, this.name);
  final Uint8List bytes;
  final String extension;
  final String name;

  bool get isPdf => extension.toLowerCase() == 'pdf';
}

/// Controller-free attachment field. Reports changes through [onChanged]:
///   picked != null  → new file to upload
///   removed == true → existing file should be removed
class AttachmentPicker extends StatefulWidget {
  const AttachmentPicker({
    super.key,
    required this.label,
    required this.onChanged,
    this.existingPath,
    this.resolveUrl,
  });

  final String label;
  final String? existingPath;

  /// Signed-URL loader for [existingPath] (defaults to personal attachments).
  final Future<String> Function(String path)? resolveUrl;
  final void Function(PickedAttachment? picked, bool removed) onChanged;

  static const maxBytes = 10 * 1024 * 1024;
  static const allowed = ['jpg', 'jpeg', 'png', 'webp', 'heic', 'pdf'];

  @override
  State<AttachmentPicker> createState() => _AttachmentPickerState();
}

class _AttachmentPickerState extends State<AttachmentPicker> {
  PickedAttachment? _picked;
  bool _removed = false;

  bool get _hasExisting => widget.existingPath != null && !_removed;

  Future<void> _choose() async {
    final s = context.s;
    final source = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!kIsWeb)
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(s.takePhoto),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(s.chooseImage),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: Text(s.chooseFile),
              onTap: () => Navigator.pop(ctx, 'file'),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      PickedAttachment? picked;
      if (source == 'file') {
        final res = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: AttachmentPicker.allowed,
          withData: true,
        );
        final f = res?.files.single;
        if (f == null || f.bytes == null) return;
        picked = PickedAttachment(
            f.bytes!, (f.extension ?? 'pdf').toLowerCase(), f.name);
      } else {
        final x = await ImagePicker().pickImage(
          source: source == 'camera' ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 2000,
          maxHeight: 2000,
          imageQuality: 85,
        );
        if (x == null) return;
        final name = x.name.toLowerCase();
        final ext = name.contains('.') ? name.split('.').last : 'jpg';
        picked = PickedAttachment(await x.readAsBytes(), ext, x.name);
      }
      if (!AttachmentPicker.allowed.contains(picked.extension)) {
        throw s.attachmentTypeError;
      }
      if (picked.bytes.lengthInBytes > AttachmentPicker.maxBytes) {
        throw s.attachmentTooLarge;
      }
      setState(() {
        _picked = picked;
        _removed = widget.existingPath != null;
      });
      widget.onChanged(_picked, _removed);
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    }
  }

  void _clear() {
    setState(() {
      _picked = null;
      _removed = widget.existingPath != null;
    });
    widget.onChanged(null, _removed);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final hasAny = _picked != null || _hasExisting;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: AppSpacing.xs, bottom: 6),
          child: Text(widget.label, style: context.text.labelMedium),
        ),
        if (!hasAny)
          OutlinedButton.icon(
            onPressed: _choose,
            icon: const Icon(Icons.attach_file_rounded),
            label: Text(s.addAttachment),
          )
        else
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: p.surfaceMuted,
              borderRadius: AppRadius.mdAll,
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: AppRadius.smAll,
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: _picked != null
                        ? (_picked!.isPdf
                            ? const _PdfThumb()
                            : Image.memory(_picked!.bytes, fit: BoxFit.cover))
                        : AttachmentThumb(
                            path: widget.existingPath!,
                            resolveUrl: widget.resolveUrl),
                  ),
                ),
                AppSpacing.gapMd,
                Expanded(
                  child: Text(
                    _picked?.name ?? s.attachmentSaved,
                    style: context.text.bodyMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: s.replace,
                  onPressed: _choose,
                  icon: const Icon(Icons.swap_horiz_rounded),
                ),
                IconButton(
                  tooltip: s.remove,
                  onPressed: _clear,
                  icon: Icon(Icons.close_rounded, color: p.expense),
                ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.only(left: AppSpacing.xs),
          child: Text(s.attachmentHint, style: context.text.bodySmall),
        ),
      ],
    );
  }
}

class _PdfThumb extends StatelessWidget {
  const _PdfThumb();

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: context.palette.expense.withAlpha(30),
        child: Icon(Icons.picture_as_pdf_rounded, color: context.palette.expense),
      );
}

/// Thumbnail of a stored attachment (signed URL, private bucket).
class AttachmentThumb extends StatelessWidget {
  const AttachmentThumb({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.resolveUrl,
  });

  final String path;
  final BoxFit fit;
  final Future<String> Function(String path)? resolveUrl;

  bool get isPdf => path.toLowerCase().endsWith('.pdf');

  @override
  Widget build(BuildContext context) {
    if (isPdf) return const _PdfThumb();
    return FutureBuilder<String>(
      future: (resolveUrl ?? FinanceRepository.attachmentUrl)(path),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        return Image.network(
          snap.data!,
          fit: fit,
          errorBuilder: (_, __, ___) =>
              const Icon(Icons.broken_image_outlined),
        );
      },
    );
  }
}

/// Opens a stored attachment in the browser / system viewer.
Future<void> openAttachment(
  BuildContext context,
  String path, {
  Future<String> Function(String path)? resolveUrl,
}) async {
  try {
    final url = await (resolveUrl ?? FinanceRepository.attachmentUrl)(path);
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (e) {
    if (context.mounted) AppToast.error(context, '$e');
  }
}
