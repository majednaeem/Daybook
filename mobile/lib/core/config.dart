import 'package:flutter/foundation.dart';

/// Build-time settings, passed with --dart-define or --dart-define-from-file.
class AppConfig {
  AppConfig._();

  static const String _fromBuild = String.fromEnvironment('API_BASE_URL');

  /// Backend address.
  /// - Set API_BASE_URL to override (for example for a real phone or a hosted server).
  /// - Chrome on your PC: the backend is at http://localhost:8000.
  /// - Android emulator: 10.0.2.2 is how the emulator reaches your PC.
  static String get apiBaseUrl {
    if (_fromBuild.isNotEmpty) return _fromBuild;
    return kIsWeb ? 'http://localhost:8000' : 'http://10.0.2.2:8000';
  }
}
