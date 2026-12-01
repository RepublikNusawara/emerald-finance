import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';
import 'profile.dart';
import '../../../core/i18n/locale_controller.dart';

/// All reads/writes of the signed-in user's profile.
/// RLS guarantees a user can only ever touch their own row.
abstract final class ProfileRepository {
  static const _table = 'profiles';
  static const _bucket = 'avatars';

  static SupabaseClient get _db => SupabaseService.require;

  static String get _uid {
    final id = _db.auth.currentUser?.id;
    if (id == null) throw StateError(currentStrings.errNotSignedIn);
    return id;
  }

  static Future<Profile> fetch() async {
    final row = await _db.from(_table).select().eq('id', _uid).single();
    return Profile.fromJson(row);
  }

  static Future<Profile> update(Map<String, dynamic> changes) async {
    final row = await _db
        .from(_table)
        .update(changes)
        .eq('id', _uid)
        .select()
        .single();
    return Profile.fromJson(row);
  }

  /// Uploads to avatars/<uid>/avatar.<ext> and stores a cache-busted URL.
  static Future<Profile> uploadAvatar(
    Uint8List bytes, {
    required String extension,
  }) async {
    final ext = extension.toLowerCase().replaceAll('jpeg', 'jpg');
    final contentType = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    final path = '$_uid/avatar.$ext';
    await _db.storage.from(_bucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(upsert: true, contentType: contentType),
        );
    final url = _db.storage.from(_bucket).getPublicUrl(path);
    final busted = '$url?v=${DateTime.now().millisecondsSinceEpoch}';
    return update({'avatar_url': busted});
  }

  static Future<void> removeAvatarFiles() async {
    final storage = _db.storage.from(_bucket);
    final files = await storage.list(path: _uid);
    if (files.isEmpty) return;
    await storage.remove([for (final f in files) '$_uid/${f.name}']);
  }
}
