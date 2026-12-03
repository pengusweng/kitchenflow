enum LoginStatus {
  idle,
  submitting,
  missingFields,
  invalidCredentials,
  networkError,

  /// A superadmin with no PIN yet; setup happens on the web dashboard.
  pinSetupRequired,

  /// Authenticated account belongs to a role without POS app permissions.
  unauthorizedRole,
}

extension LoginStatusX on LoginStatus {
  bool get isSubmitting => this == LoginStatus.submitting;

  bool get hasNotice =>
      this == LoginStatus.missingFields ||
      this == LoginStatus.invalidCredentials ||
      this == LoginStatus.networkError ||
      this == LoginStatus.pinSetupRequired ||
      this == LoginStatus.unauthorizedRole;

  /// Network problems and role access blocks shouldn't turn the inputs red.
  bool get fieldsInError =>
      this == LoginStatus.missingFields ||
      this == LoginStatus.invalidCredentials;

  String get noticeTitle => switch (this) {
    LoginStatus.missingFields => 'Required fields',
    LoginStatus.invalidCredentials => 'Not signed in',
    LoginStatus.networkError => 'Unable to connect',
    LoginStatus.pinSetupRequired => 'PIN setup needed',
    LoginStatus.unauthorizedRole => 'Access denied',
    _ => '',
  };

  String get noticeMessage => switch (this) {
    LoginStatus.missingFields => 'Enter both your username and password.',
    LoginStatus.invalidCredentials =>
      'Username or password is wrong. Check both and try again.',
    LoginStatus.networkError =>
      'Connection problem. Check your network and retry.',
    LoginStatus.pinSetupRequired =>
      'Set up your superadmin PIN on the web dashboard, then sign in here.',
    LoginStatus.unauthorizedRole =>
      'Recipe Manager accounts do not have permission to sign in to the POS app.',
    _ => '',
  };
}
