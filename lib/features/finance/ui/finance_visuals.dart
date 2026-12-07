import 'package:flutter/material.dart';

import '../../../core/i18n/strings.dart';
import '../../../core/theme/app_palette.dart';
import '../data/models.dart';

/// Icons, colors and localized names for finance entities.
abstract final class FinanceVisuals {
  static const Map<String, IconData> _icons = {
    'restaurant': Icons.restaurant_rounded,
    'directions_car': Icons.directions_car_rounded,
    'shopping_bag': Icons.shopping_bag_outlined,
    'receipt': Icons.receipt_outlined,
    'home': Icons.home_outlined,
    'grocery': Icons.local_grocery_store_outlined,
    'movie': Icons.movie_outlined,
    'health': Icons.favorite_border_rounded,
    'school': Icons.school_outlined,
    'flight': Icons.flight_outlined,
    'payments': Icons.payments_outlined,
    'storefront': Icons.storefront_outlined,
    'trending_up': Icons.trending_up_rounded,
    'gift': Icons.card_giftcard_outlined,
    'undo': Icons.undo_rounded,
    'more': Icons.more_horiz_rounded,
    'laptop': Icons.laptop_mac_rounded,
    'pie': Icons.pie_chart_outline_rounded,
    'star': Icons.star_outline_rounded,
    'key': Icons.key_rounded,
    'bolt': Icons.bolt_rounded,
    'family': Icons.family_restroom_rounded,
  };

  static IconData categoryIcon(String? key) =>
      _icons[key] ?? Icons.category_outlined;

  static String categoryName(S s, {String? slug, String? name}) =>
      (slug != null ? s.categoryNames[slug] : null) ?? name ?? s.uncategorized;

  static IconData accountIcon(AccountType t) => switch (t) {
        AccountType.cash => Icons.payments_outlined,
        AccountType.bank => Icons.account_balance_outlined,
        AccountType.ewallet => Icons.account_balance_wallet_outlined,
        AccountType.creditCard => Icons.credit_card_outlined,
        AccountType.savings => Icons.savings_outlined,
        AccountType.investment => Icons.trending_up_rounded,
        AccountType.gold => Icons.workspace_premium_outlined,
        AccountType.other => Icons.wallet_outlined,
      };

  static String accountTypeName(S s, AccountType t) => switch (t) {
        AccountType.cash => s.accCash,
        AccountType.bank => s.accBank,
        AccountType.ewallet => s.accEwallet,
        AccountType.creditCard => s.accCreditCard,
        AccountType.savings => s.accSavings,
        AccountType.investment => s.accInvestment,
        AccountType.gold => s.accGold,
        AccountType.other => s.accOther,
      };

  /// Income / expense chart colors — validated for color-vision deficiency
  /// in both modes (emerald vs red, CVD ΔE ≥ 9).
  static const Color incomeColor = Color(0xFF059669);
  static const Color expenseColor = Color(0xFFEC4647);

  static Color typeColor(BuildContext context, TxnType t) => switch (t) {
        TxnType.income => context.palette.income,
        TxnType.expense => context.palette.expense,
        TxnType.transfer => context.palette.info,
      };

  static IconData typeIcon(TxnType t) => switch (t) {
        TxnType.income => Icons.south_west_rounded,
        TxnType.expense => Icons.north_east_rounded,
        TxnType.transfer => Icons.swap_horiz_rounded,
      };

  // Categorical slots (fixed per category, never by rank).
  static const _slotsLight = [
    Color(0xFF257DE0), Color(0xFFF47230), Color(0xFF00B894), Color(0xFFF2A600),
    Color(0xFFEE7FAC), Color(0xFF008A17), Color(0xFF6A4CE2), Color(0xFFEC4647),
  ];
  static const _slotsDark = [
    Color(0xFF338CED), Color(0xFFE76624), Color(0xFF00A888), Color(0xFFD28E05),
    Color(0xFFE24D8B), Color(0xFF0AAC23), Color(0xFF9887EF), Color(0xFFEB6263),
  ];

  /// Color for a category slot (1–8); null slot → neutral "Other".
  static Color slotColor(BuildContext context, int? slot) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (slot == null || slot < 1 || slot > 8) {
      return dark ? const Color(0xFF5B6880) : const Color(0xFFA9B1BF);
    }
    return (dark ? _slotsDark : _slotsLight)[slot - 1];
  }
}
