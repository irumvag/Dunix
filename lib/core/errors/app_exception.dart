class AppException implements Exception {
  final String message;
  final String? code;

  const AppException(this.message, {this.code});

  // Redemption errors
  factory AppException.codeNotFound() => const AppException(
        'No purchase found for this code.',
        code: 'CODE_NOT_FOUND',
      );

  factory AppException.alreadyRedeemed(DateTime at) => AppException(
        'This code was already redeemed on ${_fmt(at)}.',
        code: 'ALREADY_REDEEMED',
      );

  factory AppException.codeExpired() => const AppException(
        'This code has expired.',
        code: 'EXPIRED',
      );

  factory AppException.wrongRestaurant() => const AppException(
        'This code belongs to a different restaurant.',
        code: 'WRONG_RESTAURANT',
      );

  // Auth errors
  factory AppException.unauthorized() => const AppException(
        'Incorrect password. Please try again.',
        code: 'UNAUTHORIZED',
      );

  factory AppException.accountNotFound() => const AppException(
        'No account found with this email or phone number.',
        code: 'ACCOUNT_NOT_FOUND',
      );

  factory AppException.accountDisabled() => const AppException(
        'This account has been disabled. Please contact support.',
        code: 'ACCOUNT_DISABLED',
      );

  factory AppException.invalidEmail() => const AppException(
        'Please enter a valid email address.',
        code: 'INVALID_EMAIL',
      );

  factory AppException.emailTaken() => const AppException(
        'An account with this email already exists.',
        code: 'EMAIL_TAKEN',
      );

  // Network errors
  factory AppException.network() => const AppException(
        'Network error. Please check your connection.',
        code: 'NETWORK',
      );

  factory AppException.server() => const AppException(
        'Server error. Please try again later.',
        code: 'SERVER',
      );

  factory AppException.unknown() => const AppException(
        'Something went wrong. Please try again.',
        code: 'UNKNOWN',
      );

  static String _fmt(DateTime dt) {
    final local = dt.toLocal();
    return '${local.day}/${local.month}/${local.year} ${local.hour}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  String toString() => message;
}
