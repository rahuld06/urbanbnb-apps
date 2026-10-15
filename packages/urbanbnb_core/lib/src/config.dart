/// Where the apps talk to. Override for a test server with:
///   flutter run --dart-define=API_BASE=https://staging.urbanbnb.in/api/v1
class AppConfig {
  static const String apiBase =
      String.fromEnvironment('API_BASE', defaultValue: 'https://urbanbnb.in/api/v1');

  static String get webBase {
    final i = apiBase.indexOf('/api/');
    return i > 0 ? apiBase.substring(0, i) : apiBase;
  }

  static const String supportEmailFallback = 'help@urbanbnb.in';
}
