import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/auth/auth_errors.dart';
import '../../../core/services/supabase_service.dart';
import '../../finance/data/finance_events.dart';

double _n(Object? v) => v == null ? 0 : (v is num ? v.toDouble() : double.parse('$v'));
DateTime? _day(Object? v) {
  if (v == null) return null;
  final d = DateTime.parse('$v');
  return DateTime(d.year, d.month, d.day);
}

const kSubscriptionKinds = ['streaming', 'music', 'fitness', 'software', 'cloud', 'news', 'gaming', 'other'];

class Subscription {
  const Subscription({
    required this.id,
    required this.name,
    this.kind,
    required this.amount,
    required this.currency,
    required this.frequency,
    required this.status,
    this.nextPayment,
    this.accountName,
    this.categoryIcon,
    required this.monthly,
    required this.yearly,
  });

  factory Subscription.fromJson(Map<String, dynamic> j) => Subscription(
        id: j['id'] as String,
        name: j['name'] as String,
        kind: j['kind'] as String?,
        amount: _n(j['amount']),
        currency: j['currency'] as String,
        frequency: j['frequency'] as String,
        status: j['status'] as String,
        nextPayment: _day(j['next_payment']),
        accountName: j['account_name'] as String?,
        categoryIcon: j['category_icon'] as String?,
        monthly: _n(j['monthly']),
        yearly: _n(j['yearly']),
      );

  final String id;
  final String name;
  final String? kind;
  final double amount;
  final String currency;
  final String frequency;
  final String status;
  final DateTime? nextPayment;
  final String? accountName;
  final String? categoryIcon;
  final double monthly;
  final double yearly;

  bool get isActive => status == 'active';
}

class SubscriptionTotal {
  const SubscriptionTotal(this.currency, this.monthly, this.yearly, this.count);
  final String currency;
  final double monthly;
  final double yearly;
  final int count;
}

class SubscriptionCandidate {
  const SubscriptionCandidate(this.id, this.name, this.amount, this.currency, this.frequency);
  final String id;
  final String name;
  final double amount;
  final String currency;
  final String frequency;
}

class SubscriptionsOverview {
  const SubscriptionsOverview(this.items, this.totals, this.candidates);
  final List<Subscription> items;
  final List<SubscriptionTotal> totals;
  final List<SubscriptionCandidate> candidates;
}

/// Subscriptions are recurring expenses flagged `is_subscription`; they post
/// real expense transactions on their schedule like any recurring payment.
abstract final class SubscriptionRepository {
  static SupabaseClient get _db => SupabaseService.require;

  static Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw AuthErrors.message(e);
    }
  }

  static Future<SubscriptionsOverview> overview() => _guard(() async {
        final j = await _db.rpc('subscriptions_overview') as Map<String, dynamic>;
        return SubscriptionsOverview(
          [for (final s in (j['subscriptions'] as List)) Subscription.fromJson(s as Map<String, dynamic>)],
          [
            for (final t in (j['totals'] as List))
              SubscriptionTotal(t['currency'] as String, _n(t['monthly']), _n(t['yearly']), (t['count'] as num).toInt()),
          ],
          [
            for (final c in (j['candidates'] as List))
              SubscriptionCandidate(
                  c['id'] as String, c['name'] as String, _n(c['amount']), c['currency'] as String, c['frequency'] as String),
          ],
        );
      });

  static Future<void> setSubscription(String recurringId, {required bool value, String? kind}) => _guard(() async {
        await _db
            .from('recurring_transactions')
            .update({'is_subscription': value, 'subscription_kind': value ? (kind ?? 'other') : null}).eq('id', recurringId);
        FinanceEvents.instance.changed();
      });
}
