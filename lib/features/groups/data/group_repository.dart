import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_errors.dart';
import '../../../core/finance/money.dart';
import '../../../core/services/supabase_service.dart';
import 'group_models.dart';

/// Shared groups. Every write goes through a security-definer RPC that checks
/// membership, permissions and split maths on the server. Group expenses live
/// in their own tables and are never posted as personal transactions.
abstract final class GroupRepository {
  static SupabaseClient get _db => SupabaseService.require;

  static const bucket = 'group-files';

  /// Base URL of the deployed web app, used for shareable invite links.
  static const webBase = 'https://republiknusawara.github.io/emerald-finance/';

  static String inviteLink(String token) => '$webBase#/join/$token';

  /// Accepts a full invite link or a bare token.
  static String? tokenFrom(String input) {
    final t = input.trim();
    if (t.isEmpty) return null;
    final m = RegExp(r'join/([A-Za-z0-9]+)').firstMatch(t);
    if (m != null) return m.group(1);
    return RegExp(r'^[A-Za-z0-9]{16,}$').hasMatch(t) ? t : null;
  }

  static String _d(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw AuthErrors.message(e);
    }
  }

  static Future<dynamic> _rpc(String fn, [Map<String, dynamic>? params]) =>
      _db.rpc(fn, params: params);

  // ---------------------------------------------------------------- Reads
  static Future<List<GroupSummary>> myGroups() => _guard(() async {
        final rows = await _rpc('my_groups') as List;
        return [for (final r in rows) GroupSummary.fromJson(r as Map<String, dynamic>)];
      });

  static Future<List<PendingInvite>> myInvitations() => _guard(() async {
        final rows = await _rpc('my_invitations') as List;
        return [for (final r in rows) PendingInvite.fromJson(r as Map<String, dynamic>)];
      });

  static Future<GroupOverview> overview(String groupId) => _guard(() async {
        final j = await _rpc('group_overview', {'p_group': groupId});
        return GroupOverview.fromJson(j as Map<String, dynamic>);
      });

  static Future<GroupExpenseDetail> expense(String id) => _guard(() async {
        final j = await _rpc('group_expense_detail', {'p_id': id});
        return GroupExpenseDetail.fromJson(j as Map<String, dynamic>);
      });

  static Future<List<GroupExpenseItem>> activity({int limit = 40}) => _guard(() async {
        final rows = await _rpc('my_group_activity', {'p_limit': limit}) as List;
        return [for (final r in rows) GroupExpenseItem.fromJson(r as Map<String, dynamic>)];
      });

  static Future<InvitePreview> preview(String token) => _guard(() async {
        final j = await _rpc('preview_invitation', {'p_token': token});
        return InvitePreview.fromJson(j as Map<String, dynamic>);
      });

  // ---------------------------------------------------------------- Groups
  static Future<String> createGroup({
    required String name,
    String? description,
    required GroupType type,
    required String currency,
  }) =>
      _guard(() async => await _rpc('create_group', {
            'p_name': name.trim(),
            'p_description': description?.trim() ?? '',
            'p_type': type.name,
            'p_currency': currency,
          }) as String);

  static Future<void> updateGroup({
    required String id,
    required String name,
    String? description,
    required GroupType type,
    required String currency,
    String? imagePath,
    bool clearImage = false,
  }) =>
      _guard(() => _rpc('update_group', {
            'p_group': id,
            'p_name': name.trim(),
            'p_description': description?.trim() ?? '',
            'p_type': type.name,
            'p_currency': currency,
            'p_image_path': imagePath,
            'p_clear_image': clearImage,
          }));

  static Future<void> deleteGroup(String id) =>
      _guard(() => _rpc('delete_group', {'p_group': id}));

  static Future<void> leaveGroup(String id) =>
      _guard(() => _rpc('leave_group', {'p_group': id}));

  static Future<void> removeMember(String groupId, String userId) =>
      _guard(() => _rpc('remove_member', {'p_group': groupId, 'p_user': userId}));

  // ---------------------------------------------------------------- Guests
  /// Adds a member by name only (no account, no email). Returns the guest id.
  static Future<String> addGuest(String groupId, String name) =>
      _guard(() async => await _rpc('add_guest_member', {'p_group': groupId, 'p_name': name.trim()}) as String);

  static Future<void> renameGuest(String groupId, String guestId, String name) =>
      _guard(() => _rpc('rename_guest_member', {'p_group': groupId, 'p_guest': guestId, 'p_name': name.trim()}));

  /// Link that lets the real person take over this guest's records.
  static Future<String> guestClaimLink(String groupId, String guestId) => _guard(() async {
        final token = await _rpc('create_guest_claim', {'p_group': groupId, 'p_guest': guestId}) as String;
        return inviteLink(token);
      });

  // ---------------------------------------------------------------- Invitations
  static Future<GroupInvite> createInvitation(String groupId, {String? email}) =>
      _guard(() async {
        final j = await _rpc('create_invitation', {'p_group': groupId, 'p_email': email}) as Map;
        return GroupInvite(id: j['id'] as String, token: j['token'] as String, email: j['email'] as String?);
      });

  static Future<void> revokeInvitation(String id) =>
      _guard(() => _rpc('revoke_invitation', {'p_id': id}));

  static Future<String> acceptInvitation(String token) =>
      _guard(() async => await _rpc('accept_invitation', {'p_token': token}) as String);

  static Future<void> declineInvitation(String id) =>
      _guard(() => _rpc('decline_invitation', {'p_id': id}));

  // ---------------------------------------------------------------- Expenses
  /// [splits]: user id → value (exact amount, percent or share weight).
  /// For [SplitMethod.equal] it is ignored; for [SplitMethod.selected] only
  /// the keys matter.
  static Future<String> saveExpense({
    required String groupId,
    String? id,
    required String description,
    required double amount,
    required String currency,
    required String paidBy,
    required DateTime date,
    String? categoryId,
    required SplitMethod method,
    String? notes,
    List<String> receiptPaths = const [],
    required Map<String, double> splits,
  }) =>
      _guard(() async => await _rpc('save_group_expense_receipts', {
            'p_group': groupId,
            'p_expense': id,
            'p_description': description.trim(),
            'p_amount': Money.toDb(amount, currency),
            'p_paid_by': paidBy,
            'p_date': _d(date),
            'p_category': categoryId,
            'p_method': method.name,
            'p_notes': notes?.trim() ?? '',
            'p_receipt_paths': receiptPaths,
            'p_splits': [
              for (final e in splits.entries)
                {
                  'user_id': e.key,
                  'value': method == SplitMethod.exact
                      ? Money.toDb(e.value, currency)
                      : e.value.toString(),
                },
            ],
          }) as String);

  /// Returns the receipt path of the deleted expense (to clean up storage).
  /// Deletes the expense, then its stored files ([files] = all its receipts).
  static Future<void> deleteExpense(String id, {List<String> files = const []}) => _guard(() async {
        final path = await _rpc('delete_group_expense', {'p_id': id}) as String?;
        for (final f in {...files, if (path != null) path}) {
          await removeFile(f);
        }
      });

  // ---------------------------------------------------------------- Payments
  /// Records a payment. The server checks it against the outstanding balance;
  /// it only reduces balances once the receiver confirms (a payment recorded
  /// by the receiver is confirmed immediately). [clientRef] makes retries safe.
  static Future<String> recordPayment({
    required String groupId,
    required String from,
    required String to,
    required double amount,
    required String currency,
    required PaymentMethod method,
    String? note,
    String? proofPath,
    required String clientRef,
  }) =>
      _guard(() async => await _rpc('record_payment', {
            'p_group': groupId,
            'p_from': from,
            'p_to': to,
            'p_amount': Money.toDb(amount, currency),
            'p_method': method.db,
            'p_note': note?.trim() ?? '',
            'p_proof_path': proofPath,
            'p_client_ref': clientRef,
          }) as String);

  static Future<void> confirmPayment(String id) =>
      _guard(() => _rpc('confirm_payment', {'p_id': id}));

  static Future<void> rejectPayment(String id, String reason) =>
      _guard(() => _rpc('reject_payment', {'p_id': id, 'p_reason': reason.trim()}));

  static Future<void> cancelPayment(String id) => _guard(() async {
        final path = await _rpc('cancel_payment', {'p_id': id}) as String?;
        if (path != null) await removeFile(path);
      });

  static String newClientRef() {
    final r = math.Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }

  // ---------------------------------------------------------------- Files
  static Future<String> uploadFile(
    String groupId,
    Uint8List bytes, {
    required String extension,
    String prefix = 'receipt',
  }) =>
      _guard(() async {
        final ext = extension.toLowerCase().replaceAll('jpeg', 'jpg');
        final contentType = switch (ext) {
          'png' => 'image/png',
          'webp' => 'image/webp',
          'heic' => 'image/heic',
          'pdf' => 'application/pdf',
          _ => 'image/jpeg',
        };
        final rand = math.Random.secure().nextInt(1 << 31).toRadixString(36);
        final path = '$groupId/$prefix-${DateTime.now().millisecondsSinceEpoch}-$rand.$ext';
        await _db.storage.from(bucket).uploadBinary(
              path,
              bytes,
              fileOptions: FileOptions(contentType: contentType),
            );
        return path;
      });

  static Future<String> fileUrl(String path) =>
      _guard(() => _db.storage.from(bucket).createSignedUrl(path, 600));

  static Future<void> removeFile(String path) async {
    try {
      await _db.storage.from(bucket).remove([path]);
    } catch (_) {/* already gone */}
  }
}

/// Bumps [revision] when any group the user belongs to changes (Realtime is
/// filtered by RLS, so only the user's groups arrive).
class GroupEvents extends ChangeNotifier {
  GroupEvents._() {
    AuthController.instance.addListener(_sync);
    _sync();
  }

  static final GroupEvents instance = GroupEvents._();

  static const _tables = [
    'groups',
    'group_members',
    'group_expenses',
    'group_expense_splits',
    'group_invitations',
    'group_payments',
  ];

  int _revision = 0;
  int get revision => _revision;
  RealtimeChannel? _channel;
  String? _uid;
  Timer? _debounce;

  void changed() {
    _debounce?.cancel();
    _revision++;
    notifyListeners();
  }

  void _remote() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), changed);
  }

  void _sync() {
    if (!SupabaseService.isReady) return;
    final uid = AuthController.instance.user?.id;
    if (uid == _uid) return;
    _uid = uid;
    final client = SupabaseService.require;
    if (_channel != null) {
      client.removeChannel(_channel!);
      _channel = null;
    }
    if (uid == null) {
      changed();
      return;
    }
    var ch = client.channel('groups-$uid');
    for (final t in _tables) {
      ch = ch.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: t,
        callback: (_) => _remote(),
      );
    }
    _channel = ch..subscribe();
    changed();
  }
}
