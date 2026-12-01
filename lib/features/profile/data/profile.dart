import 'package:flutter/foundation.dart';

/// Notification preference keys stored in profiles.notification_prefs.
abstract final class NotificationPref {
  static const budgetAlerts = 'budget_alerts';
  static const groupActivity = 'group_activity';
  static const paymentReminders = 'payment_reminders';
  static const productUpdates = 'product_updates';
}

@immutable
class Profile {
  const Profile({
    required this.id,
    required this.fullName,
    required this.email,
    required this.avatarUrl,
    required this.country,
    required this.currency,
    required this.language,
    required this.themeMode,
    required this.notificationPrefs,
    required this.createdAt,
  });

  final String id;
  final String fullName;
  final String? email;
  final String? avatarUrl;
  final String? country;
  final String currency;
  final String language;
  final String themeMode;
  final Map<String, bool> notificationPrefs;
  final DateTime createdAt;

  String get firstName {
    final n = fullName.trim();
    if (n.isEmpty) return '';
    return n.split(RegExp(r'\s+')).first;
  }

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'))
      ..removeWhere((p) => p.isEmpty);
    if (parts.isEmpty) return (email ?? '?').substring(0, 1).toUpperCase();
    final first = parts.first.substring(0, 1);
    final last = parts.length > 1 ? parts.last.substring(0, 1) : '';
    return (first + last).toUpperCase();
  }

  bool pref(String key) => notificationPrefs[key] ?? false;

  factory Profile.fromJson(Map<String, dynamic> json) {
    final rawPrefs = json['notification_prefs'];
    final prefs = <String, bool>{};
    if (rawPrefs is Map) {
      rawPrefs.forEach((k, v) => prefs['$k'] = v == true);
    }
    return Profile(
      id: json['id'] as String,
      fullName: (json['full_name'] as String?) ?? '',
      email: json['email'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      country: json['country'] as String?,
      currency: (json['currency'] as String?) ?? 'USD',
      language: (json['language'] as String?) ?? 'en',
      themeMode: (json['theme_mode'] as String?) ?? 'system',
      notificationPrefs: prefs,
      createdAt: DateTime.tryParse('${json['created_at']}')?.toLocal() ??
          DateTime.now(),
    );
  }

  Profile copyWith({
    String? fullName,
    String? avatarUrl,
    String? country,
    String? currency,
    String? language,
    String? themeMode,
    Map<String, bool>? notificationPrefs,
  }) {
    return Profile(
      id: id,
      fullName: fullName ?? this.fullName,
      email: email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      country: country ?? this.country,
      currency: currency ?? this.currency,
      language: language ?? this.language,
      themeMode: themeMode ?? this.themeMode,
      notificationPrefs: notificationPrefs ?? this.notificationPrefs,
      createdAt: createdAt,
    );
  }
}
