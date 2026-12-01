import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/locale_data.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/widgets.dart';
import 'data/profile_controller.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _form = GlobalKey<FormState>();
  final _ctrl = ProfileController.instance;
  late final TextEditingController _name;
  String? _country;
  late String _currency;
  late String _language;
  bool _saving = false;
  bool _uploading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = _ctrl.profile;
    _name = TextEditingController(text: p?.fullName ?? '');
    _country = p?.country;
    _currency = p?.currency ?? 'USD';
    _language = p?.language ?? 'en';
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
    if (file == null) return;
    setState(() => _uploading = true);
    try {
      final bytes = await file.readAsBytes();
      if (bytes.lengthInBytes > 2 * 1024 * 1024) {
        throw 'Image is larger than 2 MB. Choose a smaller one.';
      }
      final name = file.name.toLowerCase();
      final ext = name.contains('.') ? name.split('.').last : 'jpg';
      await _ctrl.uploadAvatar(bytes, ext);
      if (mounted) AppToast.success(context, 'Profile picture updated.');
    } catch (e) {
      if (mounted) AppToast.error(context, '$e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _ctrl.save({
        'full_name': _name.text.trim(),
        'country': _country,
        'currency': _currency,
        'language': _language,
      });
      if (!mounted) return;
      AppToast.success(context, 'Profile saved.');
      context.pop();
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final profile = _ctrl.profile;

    if (profile == null) {
      return PageScaffold(
        title: 'Edit profile',
        children: [
          AsyncStateView(
            loading: _ctrl.isLoading,
            error: _ctrl.error,
            onRetry: _ctrl.load,
          ),
        ],
      );
    }

    return PageScaffold(
      title: 'Edit profile',
      bottom: LoadingButton(
        label: 'Save changes',
        loading: _saving,
        onPressed: _save,
      ),
      children: [
        Center(
          child: ListenableBuilder(
            listenable: _ctrl,
            builder: (context, _) => Stack(
              children: [
                UserAvatar(
                  imageUrl: _ctrl.profile?.avatarUrl,
                  initials: _ctrl.profile?.initials ?? '?',
                  size: 104,
                ),
                if (_uploading)
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0x88000000),
                      ),
                      child: Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                    ),
                  ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Material(
                    color: context.colors.primary,
                    shape: CircleBorder(
                      side: BorderSide(color: p.surface, width: 3),
                    ),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _uploading ? null : _pickAvatar,
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(
                          Icons.photo_camera_outlined,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        AppSpacing.gapSm,
        Center(
          child: Text(
            'JPG, PNG or WebP · max 2 MB',
            style: context.text.bodySmall,
          ),
        ),
        AppSpacing.gapXl,
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  label: 'Full name',
                  controller: _name,
                  icon: Icons.person_outline_rounded,
                  textCapitalization: TextCapitalization.words,
                  validator: Validators.fullName,
                ),
                AppSpacing.gapLg,
                AppTextField(
                  label: 'Email',
                  controller: TextEditingController(text: profile.email),
                  icon: Icons.mail_outline_rounded,
                  enabled: false,
                ),
                AppSpacing.gapLg,
                SelectField<String>(
                  label: 'Country',
                  initialValue: _country,
                  options: [
                    for (final c in LocaleData.countries)
                      SelectOption(
                          value: c.code, label: c.name, leading: c.flag),
                  ],
                  onChanged: (v) => setState(() => _country = v),
                  validator: (v) => v == null ? 'Select your country' : null,
                ),
                AppSpacing.gapLg,
                SelectField<String>(
                  label: 'Preferred currency',
                  initialValue: _currency,
                  options: [
                    for (final c in LocaleData.currencies)
                      SelectOption(
                        value: c.code,
                        label: '${c.code} · ${c.name}',
                        leading: c.symbol,
                      ),
                  ],
                  onChanged: (v) => setState(() => _currency = v),
                ),
                AppSpacing.gapLg,
                SelectField<String>(
                  label: 'Language',
                  initialValue: _language,
                  searchable: false,
                  options: [
                    for (final l in LocaleData.languages)
                      SelectOption(value: l.code, label: l.name),
                  ],
                  onChanged: (v) => setState(() => _language = v),
                ),
                AppSpacing.gapSm,
                Text(
                  'Saved to your profile. App translations arrive in a '
                  'later stage.',
                  style: context.text.bodySmall,
                ),
                if (_error != null) ...[
                  AppSpacing.gapLg,
                  InlineMessage.error(_error!),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
