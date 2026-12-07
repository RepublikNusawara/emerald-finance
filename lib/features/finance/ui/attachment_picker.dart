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

/// Several attachments in one field (e.g. receipts of a shared expense).
/// Reports the kept stored paths and the newly picked files through
/// [onChanged]; nothing is uploaded or deleted here.
class MultiAttachmentPicker extends StatefulWidget {
  const MultiAttachmentPicker({
    super.key,
    required this.label,
    required this.onChanged,
    this.existingPaths = const [],
    this.resolveUrl,
    this.max = 10,
  });

  final String label;
  final List<String> existingPaths;
  final Future<String> Function(String path)? resolveUrl;
  final int max;
  final void Function(List<String> kept, List<PickedAttachment> picked) onChanged;

  @override
  State<MultiAttachmentPicker> createState() => _MultiAttachmentPickerState();
}

class _MultiAttachmentPickerState extends State<MultiAttachmentPicker> {
  late final List<String> _kept = [...widget.existingPaths];
  final List<PickedAttachment> _picked = [];

  int get _count => _kept.length + _picked.length;
  int get _room => widget.max - _count;

  void _notify() => widget.onChanged(List.of(_kept), List.of(_picked));

  Future<void> _choose() async {
    final s = context.s;
    if (_room <= 0) {
      AppToast.error(context, s.maxAttachments(widget.max));
      return;
    }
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
      final found = <PickedAttachment>[];
      if (source == 'file') {
        final res = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: AttachmentPicker.allowed,
          allowMultiple: true,
          withData: true,
        );
        for (final f in res?.files ?? const <PlatformFile>[]) {
          if (f.bytes == null) continue;
          found.add(PickedAttachment(f.bytes!, (f.extension ?? 'pdf').toLowerCase(), f.name));
        }
      } else if (source == 'camera') {
        final x = await ImagePicker().pickImage(
          source: ImageSource.camera,
          maxWidth: 2000,
          maxHeight: 2000,
          imageQuality: 85,
        );
        if (x != null) found.add(await _fromX(x));
      } else {
        final xs = await ImagePicker().pickMultiImage(maxWidth: 2000, maxHeight: 2000, imageQuality: 85);
        for (final x in xs) {
          found.add(await _fromX(x));
        }
      }
      if (found.isEmpty) return;
      var skipped = false;
      final ok = <PickedAttachment>[];
      for (final f in found) {
        if (!AttachmentPicker.allowed.contains(f.extension) ||
            f.bytes.lengthInBytes > AttachmentPicker.maxBytes) {
          skipped = true;
          continue;
        }
        ok.add(f);
      }
      if (ok.length > _room) {
        ok.removeRange(_room, ok.length);
        if (mounted) AppToast.error(context, s.maxAttachments(widget.max));
      } else if (skipped && mounted) {
        AppToast.error(context, s.attachmentTooLarge);
      }
      setState(() => _picked.addAll(ok));
      _notify();
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    }
  }

  static Future<PickedAttachment> _fromX(XFile x) async {
    final name = x.name.toLowerCase();
    final ext = name.contains('.') ? name.split('.').last : 'jpg';
    return PickedAttachment(await x.readAsBytes(), ext, x.name);
  }

  Widget _tile({required Widget thumb, required VoidCallback onRemove, VoidCallback? onOpen}) {
    final p = context.palette;
    return SizedBox(
      width: 88,
      height: 88,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: onOpen,
              child: ClipRRect(borderRadius: AppRadius.mdAll, child: thumb),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: Material(
              color: p.surface,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Icon(Icons.close_rounded, size: 16, color: p.expense),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: AppSpacing.xs, bottom: 6),
          child: Text(
            _count == 0 ? widget.label : '${widget.label} · $_count/${widget.max}',
            style: context.text.labelMedium,
          ),
        ),
        if (_count == 0)
          OutlinedButton.icon(
            onPressed: _choose,
            icon: const Icon(Icons.attach_file_rounded),
            label: Text(s.addAttachment),
          )
        else
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final path in _kept)
                _tile(
                  thumb: AttachmentThumb(path: path, resolveUrl: widget.resolveUrl),
                  onOpen: () => openAttachment(context, path, resolveUrl: widget.resolveUrl),
                  onRemove: () {
                    setState(() => _kept.remove(path));
                    _notify();
                  },
                ),
              for (final f in _picked)
                _tile(
                  thumb: f.isPdf ? const _PdfThumb() : Image.memory(f.bytes, fit: BoxFit.cover),
                  onRemove: () {
                    setState(() => _picked.remove(f));
                    _notify();
                  },
                ),
              if (_room > 0)
                SizedBox(
                  width: 88,
                  height: 88,
                  child: Material(
                    color: p.surfaceMuted,
                    borderRadius: AppRadius.mdAll,
                    child: InkWell(
                      borderRadius: AppRadius.mdAll,
                      onTap: _choose,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_photo_alternate_outlined, color: p.textSecondary),
                          const SizedBox(height: 2),
                          Text(s.addMore, style: context.text.bodySmall),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.only(left: AppSpacing.xs),
          child: Text(s.multiAttachmentHint(widget.max), style: context.text.bodySmall),
        ),
      ],
    );
  }
}
