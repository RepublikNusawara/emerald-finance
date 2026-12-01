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
