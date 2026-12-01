import 'package:flutter/foundation.dart';

import '../../../core/auth/auth_controller.dart';
import 'finance_events.dart';
import 'finance_repository.dart';
import 'models.dart';

/// Cached accounts (with balances) and categories for pickers & lists.
/// Reloads automatically whenever finance data changes.
class FinanceStore extends ChangeNotifier {
  FinanceStore._() {
    FinanceEvents.instance.addListener(load);
  }

  static final FinanceStore instance = FinanceStore._();

  List<Account> _accounts = const [];
  List<TxnCategory> _categories = const [];
  bool _loading = false;
  bool _loaded = false;
  String? _error;
  String? _uid;

  List<Account> get accounts => _accounts;
  List<Account> get activeAccounts =>
      _accounts.where((a) => !a.isArchived).toList();
  List<TxnCategory> get categories => _categories;
  bool get isLoading => _loading;
  bool get isLoaded => _loaded;
  String? get error => _error;

  List<TxnCategory> categoriesFor(TxnType kind) =>
      _categories.where((c) => c.kind == kind).toList();

  Account? account(String? id) {
    for (final a in _accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// Currencies the user holds, sorted.
  List<String> get currencies =>
      ({for (final a in activeAccounts) a.currency}.toList()..sort());

  Future<void> load() async {
    if (!AuthController.instance.isSignedIn) {
      _accounts = const [];
      _categories = const [];
      _loaded = false;
      notifyListeners();
      return;
    }
    final uid = AuthController.instance.user?.id;
    if (uid != _uid) {
      _uid = uid;
      _categories = const [];
    }
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        FinanceRepository.accounts(),
        if (_categories.isEmpty) FinanceRepository.categories(),
      ]);
      _accounts = results[0] as List<Account>;
      if (results.length > 1) _categories = results[1] as List<TxnCategory>;
      _loaded = true;
    } catch (e) {
      _error = '$e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }
}
