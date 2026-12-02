import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';

/// Thrown when no AI provider key is configured on the server.
class AiNotConnected implements Exception {
  const AiNotConnected();
  @override
  String toString() => 'AI is not connected yet';
}

class AiMessage {
  const AiMessage(this.role, this.content);
  final String role; // user | assistant
  final String content;
  Map<String, String> toJson() => {'role': role, 'content': content};
}

class ReceiptItem {
  const ReceiptItem(this.name, this.quantity, this.price);
  final String name;
  final double? quantity;
  final double? price;
}

/// Fields read from a receipt. Suggestions only — the user reviews and
/// confirms them before anything is saved.
class ReceiptScan {
  const ReceiptScan({
    this.merchant,
    this.date,
    this.total,
    this.currency,
    this.tax,
    this.items = const [],
    this.categorySlug,
    this.confidence,
  });

  factory ReceiptScan.fromJson(Map<String, dynamic> j) {
    double? n(Object? v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));
    DateTime? d(Object? v) {
      if (v is! String) return null;
      final p = DateTime.tryParse(v);
      return p == null ? null : DateTime(p.year, p.month, p.day);
    }

    final cur = (j['currency'] as String?)?.toUpperCase();
    return ReceiptScan(
      merchant: (j['merchant'] as String?)?.trim(),
      date: d(j['date']),
      total: n(j['total']),
      currency: cur != null && RegExp(r'^[A-Z]{3}$').hasMatch(cur) ? cur : null,
      tax: n(j['tax']),
      items: [
        for (final i in (j['items'] as List? ?? const []))
          if (i is Map && i['name'] is String) ReceiptItem(i['name'] as String, n(i['quantity']), n(i['price'])),
      ],
      categorySlug: j['category'] as String?,
      confidence: j['confidence'] as String?,
    );
  }

  final String? merchant;
  final DateTime? date;
  final double? total;
  final String? currency;
  final double? tax;
  final List<ReceiptItem> items;
  final String? categorySlug;
  final String? confidence;

  String itemsAsNotes() => [
        for (final i in items)
          '${i.quantity != null && i.quantity != 1 ? '${i.quantity!.toStringAsFixed(i.quantity! % 1 == 0 ? 0 : 2)}× ' : ''}'
              '${i.name}${i.price != null ? ' — ${i.price}' : ''}',
      ].join('\n');
}

/// Server-side AI (Supabase Edge Functions). The functions read only the
/// signed-in user's data and never write to it.
abstract final class AiRepository {
  static SupabaseClient get _db => SupabaseService.require;
  static bool? _connected;

  static Future<bool> isConnected({bool refresh = false}) async {
    if (_connected != null && !refresh) return _connected!;
    try {
      final r = await _db.functions.invoke('ai-status');
      _connected = (r.data as Map?)?['connected'] == true;
    } catch (_) {
      _connected = false;
    }
    return _connected!;
  }

  static Never _fail(Object e) {
    if (e is FunctionException) {
      final details = e.details;
      if (e.status == 503 || (details is Map && details['error'] == 'not_connected')) {
        _connected = false;
        throw const AiNotConnected();
      }
      final msg = details is Map ? (details['error'] ?? details).toString() : '$details';
      throw Exception(msg);
    }
    throw e;
  }

  static Future<String> ask(List<AiMessage> messages, {required String language}) async {
    try {
      final r = await _db.functions.invoke('ai-assistant', body: {
        'messages': [for (final m in messages) m.toJson()],
        'language': language,
      });
      return ((r.data as Map)['reply'] as String?) ?? '';
    } catch (e) {
      _fail(e);
    }
  }

  static Future<ReceiptScan> scanReceipt(String attachmentPath, {required List<String> categories}) async {
    try {
      final r = await _db.functions.invoke('receipt-scan', body: {
        'path': attachmentPath,
        'categories': categories,
      });
      return ReceiptScan.fromJson(((r.data as Map)['result'] as Map).cast<String, dynamic>());
    } catch (e) {
      _fail(e);
    }
  }
}
