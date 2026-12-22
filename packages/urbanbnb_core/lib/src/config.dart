/// Where the apps talk to. Override for a test server with:
///   flutter run --dart-define=API_BASE=https://staging.urbanbnb.in/api/v1
class AppConfig {
  static const String apiBase =
      String.fromEnvironment('API_BASE', defaultValue: 'https://urbanbnb.in/api/v1');

  static String get webBase {
    final i = apiBase.indexOf('/api/');
    return i > 0 ? apiBase.substring(0, i) : apiBase;
  }

  /// Used only until the server answers with the current addresses (GET /app-config).
  static const String guestSupportEmailFallback = 'care@urbanbnb.in';
  static const String hostSupportEmailFallback = 'hostsupport@urbanbnb.in';

  static const String partnerPage = 'urbanbnb.in/partner';

  /// Firebase project urbanbnb-27620 → Google Cloud → "Web client (auto created
  /// by Google Service)". Google sign-in on Android needs it to return an ID
  /// token for Firebase; it is public, not a secret. Passed explicitly because
  /// the google-services Gradle plugin does not always generate
  /// default_web_client_id with newer Android Gradle Plugin versions.
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '929330607119-cscebt080u5a28qmkun9lglnhl93aios.apps.googleusercontent.com',
  );
}
