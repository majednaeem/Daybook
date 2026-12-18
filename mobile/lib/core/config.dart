/// Build-time settings, passed with --dart-define or --dart-define-from-file.
class AppConfig {
  AppConfig._();

  /// The online server on Render. Used when nothing else is set.
  static const String onlineServer = 'https://nbot-ai-api.onrender.com';

  static const String _fromBuild = String.fromEnvironment('API_BASE_URL');

  /// Backend address.
  /// - Default: the online server, on phone and in Chrome alike.
  /// - Set API_BASE_URL to use a server on your own PC instead (see env/README.md).
  /// - Users can also change it inside the app (sign-in screen, or the ⋮ menu).
  static String get apiBaseUrl => _fromBuild.isNotEmpty ? _fromBuild : onlineServer;
}
