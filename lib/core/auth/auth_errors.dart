import 'package:supabase_flutter/supabase_flutter.dart';

/// Turns backend exceptions into short, user-friendly messages.
abstract final class AuthErrors {
  static String message(Object error) {
    if (error is AuthRetryableFetchException) {
      return 'Network problem. Check your connection and try again.';
    }
    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      switch (error.code) {
        case 'invalid_credentials':
          return 'Incorrect email or password.';
        case 'email_not_confirmed':
          return 'Please confirm your email first. Check your inbox.';
        case 'user_already_exists':
        case 'email_exists':
          return 'An account with this email already exists.';
        case 'weak_password':
          return 'Password is too weak. Use at least 8 characters with '
              'letters and numbers.';
        case 'same_password':
          return 'New password must be different from the current one.';
        case 'over_email_send_rate_limit':
        case 'over_request_rate_limit':
          return 'Too many attempts. Please wait a few minutes.';
        case 'email_address_invalid':
          return 'Please enter a valid email address.';
        case 'session_expired':
        case 'session_not_found':
        case 'refresh_token_not_found':
          return 'Your session has expired. Please sign in again.';
        case 'provider_disabled':
          return 'This sign-in method is not enabled yet.';
      }
      if (msg.contains('provider is not enabled') ||
          msg.contains('unsupported provider')) {
        return 'This sign-in method is not enabled yet.';
      }
      return error.message;
    }
    if (error is PostgrestException) {
      return 'Could not save your changes. Please try again.';
    }
    if (error is StorageException) {
      return 'Upload failed: ${error.message}';
    }
    if (error is StateError) {
      return error.message;
    }
    final s = error.toString();
    if (s.contains('SocketException') ||
        s.contains('ClientException') ||
        s.contains('Failed host lookup')) {
      return 'Network problem. Check your connection and try again.';
    }
    return 'Something went wrong. Please try again.';
  }
}
