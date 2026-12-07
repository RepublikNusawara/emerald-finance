/// Plain models for shared groups. Built from the jsonb read-models returned
/// by the group RPCs (group_overview, my_groups, group_expense_detail …).
library;

double _n(Object? v) => v == null ? 0 : (v is num ? v.toDouble() : double.parse('$v'));
DateTime? _dt(Object? v) => v == null ? null : DateTime.parse('$v').toLocal();
DateTime _day(Object? v) {
  final d = DateTime.parse('$v');
  return DateTime(d.year, d.month, d.day);
}

enum GroupType {
  friends,
  family,
  couple,
  housemates,
  travel,
  office,
  custom;

  static GroupType parse(String? v) =>
      GroupType.values.firstWhere((t) => t.name == v, orElse: () => GroupType.custom);
}

enum SplitMethod {
  equal,
  exact,
  percentage,
  shares,
  selected;

  static SplitMethod parse(String? v) =>
      SplitMethod.values.firstWhere((t) => t.name == v, orElse: () => SplitMethod.equal);
}

class GroupSummary {
  const GroupSummary({
    required this.id,
    required this.name,
    required this.type,
    required this.currency,
    this.description,
    this.imagePath,
    required this.memberCount,
    required this.totalExpenses,
    required this.myNet,
    this.pendingForMe = 0,
  });

  factory GroupSummary.fromJson(Map<String, dynamic> j) => GroupSummary(
        id: j['id'] as String,
        name: j['name'] as String,
        type: GroupType.parse(j['type'] as String?),
        currency: j['currency'] as String,
        description: j['description'] as String?,
        imagePath: j['image_path'] as String?,
        memberCount: (j['member_count'] as num?)?.toInt() ?? 0,
        totalExpenses: _n(j['total_expenses']),
        myNet: _n(j['my_net']),
        pendingForMe: (j['pending_for_me'] as num?)?.toInt() ?? 0,
      );

  final String id;
  final String name;
  final GroupType type;
  final String currency;
  final String? description;
  final String? imagePath;
  final int memberCount;
  final double totalExpenses;

  /// > 0 others owe me, < 0 I owe others (confirmed payments only).
  final double myNet;

  /// Payments to me waiting for my confirmation.
  final int pendingForMe;
}

class GroupMember {
  const GroupMember({
    required this.userId,
    required this.name,
    this.avatarUrl,
    required this.isOwner,
    required this.net,
    this.isFormer = false,
    this.isGuest = false,
    this.paid = 0,
    this.share = 0,
    this.sent = 0,
    this.received = 0,
    this.pendingOut = 0,
    this.pendingIn = 0,
  });

  factory GroupMember.fromJson(Map<String, dynamic> j) => GroupMember(
        userId: j['user_id'] as String,
        name: (j['name'] as String?) ?? 'Member',
        avatarUrl: j['avatar_url'] as String?,
        isOwner: j['role'] == 'owner',
        isFormer: j['role'] == 'former',
        isGuest: j['is_guest'] == true,
        net: _n(j['net']),
        paid: _n(j['paid']),
        share: _n(j['share']),
        sent: _n(j['sent']),
        received: _n(j['received']),
        pendingOut: _n(j['pending_out']),
        pendingIn: _n(j['pending_in']),
      );

  final String userId;
  final String name;
  final String? avatarUrl;
  final bool isOwner;
  final bool isFormer;

  /// Added by name only (no account). Can be claimed by a real account later.
  final bool isGuest;

  /// paid − share + sent − received (server-calculated).
  final double net;
  final double paid;
  final double share;
  final double sent;
  final double received;
  final double pendingOut;
  final double pendingIn;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }
}

/// One suggested transfer from the server's minimum-transfer plan.
class SettlementSuggestion {
  const SettlementSuggestion(this.from, this.to, this.amount);
  final String from;
  final String to;
  final double amount;
}

enum PaymentMethod {
  cash,
  bankTransfer,
  eWallet,
  card,
  other;

  String get db => switch (this) {
        PaymentMethod.bankTransfer => 'bank_transfer',
        PaymentMethod.eWallet => 'e_wallet',
        _ => name,
      };

  static PaymentMethod parse(String? v) =>
      PaymentMethod.values.firstWhere((m) => m.db == v, orElse: () => PaymentMethod.other);
}

enum PaymentStatus {
  pending,
  confirmed,
  rejected,
  cancelled;

  static PaymentStatus parse(String? v) =>
      PaymentStatus.values.firstWhere((m) => m.name == v, orElse: () => PaymentStatus.pending);
}

class GroupPayment {
  const GroupPayment({
    required this.id,
    required this.from,
    required this.to,
    required this.amount,
    required this.currency,
    required this.method,
    this.note,
    this.proofPath,
    required this.status,
    required this.recordedBy,
    this.respondedAt,
    this.responseNote,
    required this.createdAt,
  });

  factory GroupPayment.fromJson(Map<String, dynamic> j) => GroupPayment(
        id: j['id'] as String,
        from: j['from_user'] as String,
        to: j['to_user'] as String,
        amount: _n(j['amount']),
        currency: j['currency'] as String,
        method: PaymentMethod.parse(j['method'] as String?),
        note: j['note'] as String?,
        proofPath: j['proof_path'] as String?,
        status: PaymentStatus.parse(j['status'] as String?),
        recordedBy: j['recorded_by'] as String,
        respondedAt: _dt(j['responded_at']),
        responseNote: j['response_note'] as String?,
        createdAt: _dt(j['created_at']) ?? DateTime.now(),
      );

  final String id;
  final String from;
  final String to;
  final double amount;
  final String currency;
  final PaymentMethod method;
  final String? note;
  final String? proofPath;
  final PaymentStatus status;
  final String recordedBy;
  final DateTime? respondedAt;
  final String? responseNote;
  final DateTime createdAt;
}

class GroupExpenseItem {
  const GroupExpenseItem({
    required this.id,
    required this.description,
    required this.amount,
    required this.currency,
    required this.paidBy,
    required this.date,
    this.categorySlug,
    this.categoryName,
    this.categoryIcon,
    this.myShare,
    this.groupId,
    this.groupName,
    this.paidByName,
  });

  factory GroupExpenseItem.fromJson(Map<String, dynamic> j) => GroupExpenseItem(
        id: j['id'] as String,
        description: j['description'] as String,
        amount: _n(j['amount']),
        currency: j['currency'] as String,
        paidBy: j['paid_by'] as String,
        date: _day(j['occurred_on']),
        categorySlug: j['category_slug'] as String?,
        categoryName: j['category_name'] as String?,
        categoryIcon: j['category_icon'] as String?,
        myShare: j['my_share'] == null ? null : _n(j['my_share']),
        groupId: j['group_id'] as String?,
        groupName: j['group_name'] as String?,
        paidByName: j['paid_by_name'] as String?,
      );

  final String id;
  final String description;
  final double amount;
  final String currency;
  final String paidBy;
  final DateTime date;
  final String? categorySlug;
  final String? categoryName;
  final String? categoryIcon;
  final double? myShare;
  final String? groupId;
  final String? groupName;
  final String? paidByName;
}

class GroupInvite {
  const GroupInvite({required this.id, required this.token, this.email});
  final String id;
  final String token;
  final String? email;
}

class GroupOverview {
  const GroupOverview({
    required this.id,
    required this.name,
    this.description,
    required this.type,
    required this.currency,
    this.imagePath,
    required this.isOwner,
    required this.me,
    required this.memberCount,
    required this.totalExpenses,
    required this.expenseCount,
    required this.members,
    required this.suggestions,
    required this.myOwe,
    required this.myOwed,
    required this.payments,
    required this.recent,
    required this.invitations,
  });

  factory GroupOverview.fromJson(Map<String, dynamic> j) {
    final g = j['group'] as Map<String, dynamic>;
    return GroupOverview(
      id: g['id'] as String,
      name: g['name'] as String,
      description: g['description'] as String?,
      type: GroupType.parse(g['type'] as String?),
      currency: g['currency'] as String,
      imagePath: g['image_path'] as String?,
      isOwner: g['my_role'] == 'owner',
      me: j['me'] as String,
      memberCount: (j['member_count'] as num).toInt(),
      totalExpenses: _n(j['total_expenses']),
      expenseCount: (j['expense_count'] as num).toInt(),
      members: [
        for (final m in (j['members'] as List)) GroupMember.fromJson(m as Map<String, dynamic>)
      ],
      suggestions: [
        for (final d in (j['suggestions'] as List))
          SettlementSuggestion(d['from'] as String, d['to'] as String, _n(d['amount'])),
      ],
      myOwe: _n(j['my_owe']),
      myOwed: _n(j['my_owed']),
      payments: [
        for (final p in (j['payments'] as List)) GroupPayment.fromJson(p as Map<String, dynamic>)
      ],
      recent: [
        for (final e in (j['recent'] as List)) GroupExpenseItem.fromJson(e as Map<String, dynamic>)
      ],
      invitations: [
        for (final i in (j['invitations'] as List))
          GroupInvite(id: i['id'] as String, token: i['token'] as String, email: i['email'] as String?),
      ],
    );
  }

  final String id;
  final String name;
  final String? description;
  final GroupType type;
  final String currency;
  final String? imagePath;
  final bool isOwner;
  final String me;
  final int memberCount;
  final double totalExpenses;
  final int expenseCount;
  final List<GroupMember> members;

  /// Server plan of the fewest transfers that settles everyone, after
  /// payments already waiting for confirmation.
  final List<SettlementSuggestion> suggestions;
  final double myOwe;
  final double myOwed;
  final List<GroupPayment> payments;
  final List<GroupExpenseItem> recent;
  final List<GroupInvite> invitations;

  GroupMember? member(String id) {
    for (final m in members) {
      if (m.userId == id) return m;
    }
    return null;
  }

  String nameOf(String id, {required String fallback}) => member(id)?.name ?? fallback;

  double get myNet => member(me)?.net ?? 0;

  /// Current (non-former) members.
  List<GroupMember> get activeMembers => [for (final m in members) if (!m.isFormer) m];

  /// Current members with an account (guests excluded).
  int get accountMemberCount => [for (final m in activeMembers) if (!m.isGuest) m].length;

  bool isGuest(String id) => member(id)?.isGuest ?? false;

  List<GroupPayment> get awaitingMyConfirmation =>
      [for (final p in payments) if (p.status == PaymentStatus.pending && p.to == me) p];

  List<GroupPayment> get myPendingSent =>
      [for (final p in payments) if (p.status == PaymentStatus.pending && p.from == me) p];
}

class SplitShare {
  const SplitShare({
    required this.id,
    required this.userId,
    required this.name,
    required this.share,
    this.input,
    required this.settled,
    this.settledAt,
  });

  factory SplitShare.fromJson(Map<String, dynamic> j) => SplitShare(
        id: j['id'] as String,
        userId: j['user_id'] as String,
        name: (j['name'] as String?) ?? 'Member',
        share: _n(j['share']),
        input: j['input'] == null ? null : _n(j['input']),
        settled: j['settled'] as bool? ?? false,
        settledAt: _dt(j['settled_at']),
      );

  final String id;
  final String userId;
  final String name;
  final double share;
  final double? input;
  final bool settled;
  final DateTime? settledAt;
}

class HistoryEntry {
  const HistoryEntry({required this.action, required this.actor, required this.detail, required this.at});

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        action: j['action'] as String,
        actor: (j['actor'] as String?) ?? '',
        detail: (j['detail'] as Map?)?.cast<String, dynamic>() ?? const {},
        at: _dt(j['at']) ?? DateTime.now(),
      );

  final String action;
  final String actor;
  final Map<String, dynamic> detail;
  final DateTime at;
}

class GroupExpenseDetail {
  const GroupExpenseDetail({
    required this.id,
    required this.groupId,
    required this.description,
    required this.amount,
    required this.currency,
    required this.paidBy,
    required this.paidByName,
    required this.createdBy,
    required this.createdByName,
    required this.date,
    required this.method,
    this.categoryId,
    this.categorySlug,
    this.categoryName,
    this.categoryIcon,
    this.notes,
    this.receiptPaths = const [],
    required this.me,
    required this.isOwner,
    required this.splits,
    required this.history,
  });

  factory GroupExpenseDetail.fromJson(Map<String, dynamic> j) {
    final e = j['expense'] as Map<String, dynamic>;
    return GroupExpenseDetail(
      id: e['id'] as String,
      groupId: e['group_id'] as String,
      description: e['description'] as String,
      amount: _n(e['amount']),
      currency: e['currency'] as String,
      paidBy: e['paid_by'] as String,
      paidByName: (e['paid_by_name'] as String?) ?? 'Member',
      createdBy: e['created_by'] as String,
      createdByName: (e['created_by_name'] as String?) ?? 'Member',
      date: _day(e['occurred_on']),
      method: SplitMethod.parse(e['split_method'] as String?),
      categoryId: e['category_id'] as String?,
      categorySlug: e['category_slug'] as String?,
      categoryName: e['category_name'] as String?,
      categoryIcon: e['category_icon'] as String?,
      notes: e['notes'] as String?,
      receiptPaths: [
        for (final x in (e['receipt_paths'] as List?) ?? [if (e['receipt_path'] != null) e['receipt_path']])
          x as String,
      ],
      me: j['me'] as String,
      isOwner: j['my_role'] == 'owner',
      splits: [for (final s in (j['splits'] as List)) SplitShare.fromJson(s as Map<String, dynamic>)],
      history: [for (final h in (j['history'] as List)) HistoryEntry.fromJson(h as Map<String, dynamic>)],
    );
  }

  final String id;
  final String groupId;
  final String description;
  final double amount;
  final String currency;
  final String paidBy;
  final String paidByName;
  final String createdBy;
  final String createdByName;
  final DateTime date;
  final SplitMethod method;
  final String? categoryId;
  final String? categorySlug;
  final String? categoryName;
  final String? categoryIcon;
  final String? notes;
  /// All receipts / proofs (up to 10), in the order they were added.
  final List<String> receiptPaths;
  String? get receiptPath => receiptPaths.isEmpty ? null : receiptPaths.first;
  final String me;
  final bool isOwner;
  final List<SplitShare> splits;
  final List<HistoryEntry> history;

  bool get canEdit => me == createdBy || me == paidBy || isOwner;
}

class InvitePreview {
  const InvitePreview({
    required this.valid,
    this.groupId,
    this.name,
    this.type,
    this.currency,
    this.memberCount = 0,
    this.invitedBy,
    this.email,
    this.alreadyMember = false,
    this.guestName,
  });

  factory InvitePreview.fromJson(Map<String, dynamic> j) => InvitePreview(
        valid: j['valid'] == true,
        groupId: j['group_id'] as String?,
        name: j['name'] as String?,
        type: j['type'] == null ? null : GroupType.parse(j['type'] as String?),
        currency: j['currency'] as String?,
        memberCount: (j['member_count'] as num?)?.toInt() ?? 0,
        invitedBy: j['invited_by'] as String?,
        email: j['email'] as String?,
        alreadyMember: j['already_member'] == true,
        guestName: j['guest_name'] as String?,
      );

  final bool valid;
  final String? groupId;
  final String? name;
  final GroupType? type;
  final String? currency;
  final int memberCount;
  final String? invitedBy;
  final String? email;
  final bool alreadyMember;

  /// Set when the link claims a guest's records instead of a normal invite.
  final String? guestName;
  bool get isGuestClaim => guestName != null;
}

class PendingInvite {
  const PendingInvite({
    required this.id,
    required this.token,
    required this.groupName,
    required this.type,
    required this.currency,
    required this.invitedBy,
  });

  factory PendingInvite.fromJson(Map<String, dynamic> j) => PendingInvite(
        id: j['id'] as String,
        token: j['token'] as String,
        groupName: j['name'] as String,
        type: GroupType.parse(j['type'] as String?),
        currency: j['currency'] as String,
        invitedBy: (j['invited_by'] as String?) ?? '',
      );

  final String id;
  final String token;
  final String groupName;
  final GroupType type;
  final String currency;
  final String invitedBy;
}
