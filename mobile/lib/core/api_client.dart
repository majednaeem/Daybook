import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';

/// Result of asking the backend whether it is up.
enum ServerStatus { checking, online, offline }

/// Thin wrapper around the backend's REST API.
class ApiClient {
  ApiClient({http.Client? httpClient, String? baseUrl})
      : _http = httpClient ?? http.Client(),
        _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _http;
  final String _baseUrl;

  static const _timeout = Duration(seconds: 5);

  /// Calls GET /api/v1/health and reports whether the server answered OK.
  Future<ServerStatus> checkHealth() async {
    try {
      final response = await _http
          .get(Uri.parse('$_baseUrl/api/v1/health'))
          .timeout(_timeout);
      if (response.statusCode != 200) return ServerStatus.offline;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      return body['status'] == 'ok' ? ServerStatus.online : ServerStatus.offline;
    } on Exception {
      return ServerStatus.offline;
    }
  }

  void close() => _http.close();
}
