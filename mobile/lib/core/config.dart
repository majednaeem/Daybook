/// Build-time settings, passed with --dart-define or --dart-define-from-file.
class AppConfig {
  AppConfig._();

  /// Backend address. 10.0.2.2 is how the Android emulator reaches your PC.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );
}
