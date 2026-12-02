import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/locale_data.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/widgets.dart';
import '../../profile/data/profile_controller.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';
import 'group_visuals.dart';

/// Create or edit a group: name, image, description, type and currency.
class GroupEditorPage extends StatefulWidget {
  const GroupEditorPage({super.key, this.group});

  final GroupOverview? group;

  /// Returns the group id when saved.
  static Future<String?> open(BuildContext context, {GroupOverview? group}) =>
      Navigator.of(context, rootNavigator: true).push<String>(
        MaterialPageRoute(builder: (_) => GroupEditorPage(group: group)),
      );

  @override
  State<GroupEditorPage> createState() => _GroupEditorPageState();
}

class _GroupEditorPageState extends State<GroupEditorPage> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  late GroupType _type;
  late String _currency;
  Uint8List? _image;
  String _imageExt = 'jpg';
  bool _clearImage = false;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.group != null;
  bool get _currencyLocked => (widget.group?.expenseCount ?? 0) > 0;

  @override
  void initState() {
    super.initState();
    final g = widget.group;
    _name = TextEditingController(text: g?.name ?? '');
    _description = TextEditingController(text: g?.description ?? '');
    _type = g?.type ?? GroupType.friends;
    _currency = g?.currency ?? ProfileController.instance.profile?.currency ?? 'IDR';
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (x == null) return;
      final name = x.name.toLowerCase();
      final ext = name.contains('.') ? name.split('.').last : 'jpg';
      final bytes = await x.readAsBytes();
      if (!mounted) return;
      if (!['jpg', 'jpeg', 'png', 'webp', 'heic'].contains(ext)) {
        AppToast.error(context, context.s.attachmentTypeError);
        return;
      }
      if (bytes.lengthInBytes > 5 * 1024 * 1024) {
        AppToast.error(context, context.s.attachmentTooLarge);
        return;
      }
      setState(() {
        _image = bytes;
        _imageExt = ext;
        _clearImage = false;
      });
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    String? uploaded;
    try {
      final id = widget.group?.id ??
          await GroupRepository.createGroup(
            name: _name.text,
            description: _description.text,
            type: _type,
            currency: _currency,
          );
      if (_image != null) {
        uploaded = await GroupRepository.uploadFile(id, _image!, extension: _imageExt, prefix: 'cover');
      }
      if (_isEdit || uploaded != null) {
        await GroupRepository.updateGroup(
          id: id,
          name: _name.text,
          description: _description.text,
          type: _type,
          currency: _currency,
          imagePath: uploaded,
          clearImage: _clearImage,
        );
      }
      final old = widget.group?.imagePath;
      if (old != null && (uploaded != null || _clearImage)) {
        await GroupRepository.removeFile(old);
      }
      GroupEvents.instance.changed();
      if (!mounted) return;
      AppToast.success(context, _isEdit ? context.s.groupSaved : context.s.groupCreated);
      Navigator.of(context).pop(id);
    } catch (e) {
      if (uploaded != null) await GroupRepository.removeFile(uploaded);
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final existingImage = _clearImage ? null : widget.group?.imagePath;

    Widget preview;
    if (_image != null) {
      preview = ClipOval(
        child: Image.memory(_image!, width: 88, height: 88, fit: BoxFit.cover),
      );
    } else {
      preview = GroupAvatar(type: _type, imagePath: existingImage, size: 88);
    }

    return PageScaffold(
      title: _isEdit ? s.editGroup : s.createGroup,
      bottom: LoadingButton(
        label: _isEdit ? s.save : s.createGroup,
        loading: _saving,
        onPressed: _save,
      ),
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Column(
                  children: [
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _pickImage,
                      child: preview,
                    ),
                    AppSpacing.gapSm,
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton.icon(
                          onPressed: _pickImage,
                          icon: const Icon(Icons.photo_camera_outlined, size: 18),
                          label: Text(s.groupImage),
                        ),
                        if (_image != null || existingImage != null)
                          IconButton(
                            tooltip: s.remove,
                            onPressed: () => setState(() {
                              _image = null;
                              _clearImage = widget.group?.imagePath != null;
                            }),
                            icon: Icon(Icons.close_rounded, color: p.expense),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              AppSpacing.gapLg,
              AppTextField(
                label: s.groupName,
                controller: _name,
                hint: s.groupNameHint,
                icon: Icons.groups_outlined,
                textCapitalization: TextCapitalization.sentences,
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return s.isRequired(s.groupName);
                  if (t.length > 60) return s.vTooLong(60);
                  return null;
                },
              ),
              AppSpacing.gapLg,
              AppTextField(
                label: s.description,
                controller: _description,
                hint: s.groupDescriptionHint,
                icon: Icons.short_text_rounded,
                textCapitalization: TextCapitalization.sentences,
                validator: (v) => (v ?? '').trim().length > 200 ? s.vTooLong(200) : null,
              ),
              AppSpacing.gapLg,
              Text(s.groupType, style: context.text.labelMedium),
              AppSpacing.gapSm,
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final t in GroupType.values)
                    ChoiceChip(
                      avatar: Icon(GroupVisuals.typeIcon(t), size: 18),
                      label: Text(GroupVisuals.typeName(s, t)),
                      selected: _type == t,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _type = t),
                      shape: StadiumBorder(side: BorderSide(color: p.border)),
                    ),
                ],
              ),
              AppSpacing.gapLg,
              IgnorePointer(
                ignoring: _currencyLocked,
                child: Opacity(
                  opacity: _currencyLocked ? 0.6 : 1,
                  child: SelectField<String>(
                    label: s.currency,
                    initialValue: _currency,
                    options: [
                      for (final c in LocaleData.currencies)
                        SelectOption(
                          value: c.code,
                          label: '${c.code} · ${c.localName(s.code)}',
                          leading: c.symbol,
                        ),
                    ],
                    onChanged: (v) => setState(() => _currency = v),
                  ),
                ),
              ),
              AppSpacing.gapXs,
              Text(
                _currencyLocked ? s.errGroupCurrencyLocked : s.groupCurrencyNote,
                style: context.text.bodySmall,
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
