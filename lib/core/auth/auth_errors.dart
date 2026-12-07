import 'package:supabase_flutter/supabase_flutter.dart';

import '../i18n/locale_controller.dart';

/// Turns backend exceptions into short, user-friendly messages.
abstract final class AuthErrors {
  static String message(Object error) {
    final t = currentStrings;
    if (error is AuthRetryableFetchException) {
      return t.errNetwork;
    }
    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      switch (error.code) {
        case 'invalid_credentials':
          return t.errInvalidCredentials;
        case 'email_not_confirmed':
          return t.errEmailNotConfirmed;
        case 'user_already_exists':
        case 'email_exists':
          return t.errUserExists;
        case 'weak_password':
          return t.errWeakPassword;
        case 'same_password':
          return t.errSamePassword;
        case 'over_email_send_rate_limit':
        case 'over_request_rate_limit':
          return t.errRateLimit;
        case 'email_address_invalid':
          return t.errInvalidEmail;
        case 'session_expired':
        case 'session_not_found':
        case 'refresh_token_not_found':
          return t.errSessionExpired;
        case 'provider_disabled':
          return t.errProviderDisabled;
      }
      if (msg.contains('provider is not enabled') ||
          msg.contains('unsupported provider')) {
        return t.errProviderDisabled;
      }
      return error.message;
    }
    if (error is PostgrestException) {
      final m = error.message;
      if (m.contains('Currency cannot change')) return t.errCurrencyLocked;
      if (m.contains('Received amount is required') ||
          m.contains('Exchange rate is required')) {
        return t.errReceivedRequired;
      }
      if (m.contains('Account is archived')) return t.errAccountArchived;
      if (m.contains('Settle your group balances')) return t.errSettleBeforeDeleting;
      if (m.contains('Settle your balances')) return t.errSettleBeforeLeaving;
      if (m.contains('Payment exceeds')) return t.errPaymentExceeds;
      if (m.contains('Nothing to settle')) return t.errNothingToSettle;
      if (m.contains('no longer pending')) return t.errPaymentNotPending;
      if (m.contains('Give a reason')) return t.errRejectReason;
      if (m.contains('unsettled balances')) return t.errMemberHasBalance;
      if (m.contains('invalid or has expired')) return t.errInviteInvalid;
      if (m.contains('different email')) return t.errInviteOtherEmail;
      if (m.contains('Already a member')) return t.errAlreadyMember;
      if (m.contains('member with this name')) return t.errGuestNameTaken;
      if (m.contains('investment_holdings_unique')) return t.errHoldingExists;
      if (m.contains('match the account exchange') || m.contains('Choose an investment account')) return t.errHoldingAccount;
      if (m.contains('Enter a name')) return t.errGuestName;
      if (m.contains('Exact amounts')) return t.errSplitExact;
      if (m.contains('Percentages must')) return t.errSplitPercent;
      if (m.contains('Choose at least one')) return t.errSplitParticipants;
      if (m.contains('cannot change once it has expenses')) return t.errGroupCurrencyLocked;
      if (m.contains('Group not found')) return t.errGroupNotFound;
      if (m.startsWith('Only the')) return t.errNotAllowed;
      return t.errSaveFailed;
    }
    if (error is StorageException) {
      return t.errUploadFailed(error.message);
    }
    if (error is StateError) {
      return error.message;
    }
    final s = error.toString();
    if (s.contains('SocketException') ||
        s.contains('ClientException') ||
        s.contains('Failed host lookup')) {
      return t.errNetwork;
    }
    return t.errGeneric;
  }
}
