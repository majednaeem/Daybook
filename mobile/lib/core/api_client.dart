import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'formatting.dart';
import 'models.dart';

/// Result of asking the backend whether it is up.
enum ServerStatus { checking, online, offline }

/// Why a request failed, so screens can show a message in the user's language.
enum ApiErrorKind { network, unauthorized, notFound, conflict, validation, server }

class ApiException implements Exception {
  const ApiException(this.kind, [this.detail]);

  final ApiErrorKind kind;
  final String? detail;

  @override
  String toString() => 'ApiException($kind, $detail)';
}

/// Successful sign-in or sign-up.
class AuthResult {
  const AuthResult(this.token, this.user);
  final String token;
  final User user;
}

/// Thin wrapper around the backend's REST API.
class ApiClient {
  ApiClient({http.Client? httpClient, String? baseUrl})
      : _http = httpClient ?? http.Client(),
        _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _http;
  final String _baseUrl;

  /// Set after sign-in; sent as a Bearer token on every request.
  String? token;

  static const _timeout = Duration(seconds: 10);

  Uri _uri(String path) => Uri.parse('$_baseUrl/api/v1$path');

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<dynamic> _send(Future<http.Response> Function() request) async {
    final http.Response response;
    try {
      response = await request().timeout(_timeout);
    } on TimeoutException {
      throw const ApiException(ApiErrorKind.network);
    } on http.ClientException {
      throw const ApiException(ApiErrorKind.network);
    } on Exception {
      throw const ApiException(ApiErrorKind.network);
    }

    // 204 No Content (for example after a delete) has no body.
    final body = response.body.isEmpty ? null : _tryDecode(response.body);
    final code = response.statusCode;
    if (code >= 200 && code < 300) return body;

    final detail = body is Map && body['detail'] is String ? body['detail'] as String : null;
    throw ApiException(
      switch (code) {
        401 => ApiErrorKind.unauthorized,
        404 => ApiErrorKind.notFound,
        409 => ApiErrorKind.conflict,
        422 => ApiErrorKind.validation,
        _ => ApiErrorKind.server,
      },
      detail,
    );
  }

  static dynamic _tryDecode(String text) {
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  /// Calls GET /health and reports whether the server and database are up.
  Future<ServerStatus> checkHealth() async {
    try {
      final body = await _send(() => _http.get(_uri('/health')));
      return body is Map && body['status'] == 'ok' ? ServerStatus.online : ServerStatus.offline;
    } on ApiException {
      return ServerStatus.offline;
    }
  }

  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
    required String language,
  }) async {
    final body = await _send(() => _http.post(
          _uri('/auth/register'),
          headers: _headers,
          body: jsonEncode(
              {'name': name, 'email': email, 'password': password, 'language': language}),
        ));
    return _authResult(body);
  }

  Future<AuthResult> login({required String email, required String password}) async {
    final body = await _send(() => _http.post(
          _uri('/auth/login'),
          headers: _headers,
          body: jsonEncode({'email': email, 'password': password}),
        ));
    return _authResult(body);
  }

  Future<User> me() async {
    final body = await _send(() => _http.get(_uri('/auth/me'), headers: _headers));
    return User.fromJson(body as Map<String, dynamic>);
  }

  // ---------- Tasks ----------

  /// done: null = all, false = open, true = finished.
  Future<List<Task>> listTasks({bool? done}) async {
    final query = done == null ? '' : '?done=$done';
    final body = await _send(() => _http.get(_uri('/tasks$query'), headers: _headers));
    return (body as List).map((j) => Task.fromJson(j as Map<String, dynamic>)).toList();
  }

  Future<Task> createTask({
    required String title,
    required Priority priority,
    DateTime? dueDate,
  }) async {
    final body = await _send(() => _http.post(
          _uri('/tasks'),
          headers: _headers,
          body: jsonEncode({
            'title': title,
            'priority': priority.name,
            'due_date': dueDate == null ? null : isoDate(dueDate),
          }),
        ));
    return Task.fromJson(body as Map<String, dynamic>);
  }

  /// Sends only the fields you pass. Use [clearDueDate] to remove the due date.
  Future<Task> updateTask(
    String id, {
    String? title,
    Priority? priority,
    DateTime? dueDate,
    bool clearDueDate = false,
    bool? isDone,
  }) async {
    final changes = <String, dynamic>{
      'title': ?title, // '?' = only add this key when title is not null
      if (priority != null) 'priority': priority.name,
      if (dueDate != null) 'due_date': isoDate(dueDate),
      if (clearDueDate) 'due_date': null,
      'is_done': ?isDone,
    };
    final body = await _send(() =>
        _http.patch(_uri('/tasks/$id'), headers: _headers, body: jsonEncode(changes)));
    return Task.fromJson(body as Map<String, dynamic>);
  }

  Future<void> deleteTask(String id) async {
    await _send(() => _http.delete(_uri('/tasks/$id'), headers: _headers));
  }

  AuthResult _authResult(dynamic body) {
    final map = body as Map<String, dynamic>;
    return AuthResult(
      map['access_token'] as String,
      User.fromJson(map['user'] as Map<String, dynamic>),
    );
  }

  void close() => _http.close();
}
