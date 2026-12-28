class ApiConstants {
  ApiConstants._();

  // API Base URL. Override per environment at build time:
  //   flutter run --dart-define=API_BASE_URL=https://staging-api.reweu.app
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.reweu.app',
   // defaultValue: 'https://5b9f-182-188-90-2.ngrok-free.app',
  );

  // Endpoints
  static const String login = '/api/users/login';
  static const String refreshToken = '/api/auth/refresh';
  static const String logout = '/api/auth/logout';
  static const String logoutAll = '/api/auth/logout-all';
  static const String myBusinesses = '/api/business/my-businesses';
  static const String myBranches = '/api/businessBranch/my-branches';
  static const String businesses = '/api/business/getAllBusinesses';
  static const String userProfile = '/api/users/getProfile';
  static const String incidentsByBusiness = '/api/incidents/business';
  static const String incidentDetails = '/api/incidents';
  static const String incidentAnalytics = '/api/incidents/analytics/business';
  static const String reviewsByBusiness = '/api/reviews/business';
  static const String registerDevice = '/api/users/devices/register';
  static const String unregisterDevice = '/api/users/devices/unregister';
  static const String supportConfig = '/api/config/support';
  static const String supportChatMessages = '/api/support/chat/messages';
}

class AppConfig {
  AppConfig._();

  static const String appName = 'Reweu Business';

  /// Incidents fetched per page (the backend clamps to 1..100).
  static const int incidentPageSize = 20;

  /// Branches fetched when building the branch selector.
  static const int branchPageSize = 100;

  /// How long the app may sit in the background before biometrics are
  /// required again.
  static const Duration lockAfter = Duration(seconds: 60);

  /// Service recovery vouchers.
  static const String voucherCurrency = 'PKR';
  static const double maxVoucherAmount = 50000;
  static const int maxVoucherInputLength = 7;

  /// Incident note and resolution summary limits.
  static const int minResolutionSummaryLength = 10;
  static const int maxResolutionSummaryLength = 500;
  static const int maxNoteLength = 500;

  /// Android notification channel for incident alerts.
  static const String incidentChannelId = 'incident_alerts';
}
