import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'formatting.dart';
import 'models.dart';

/// Result of asking the backend whether it is up.
enum ServerStatus { checking, online, offline }

/// Why a request failed, so screens can show a message in the user's language.
enum ApiErrorKind { network, timeout, unauthorized, notFound, conflict, validation, unavailable, server }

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
        baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _http;

  /// Server address, like http://192.168.0.105:8000. The user can change it in the app.
  String baseUrl;

  /// Set after sign-in; sent as a Bearer token on every request.
  String? token;

  /// Long enough for a free Render server to wake up (it sleeps after 15 idle minutes, waking takes about a minute).
  static const _timeout = Duration(seconds: 75);

  Uri _uri(String path) => Uri.parse('$baseUrl/api/v1$path');

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<dynamic> _send(Future<http.Response> Function() request,
      {Duration timeout = _timeout}) async {
    final http.Response response;
    try {
      response = await request().timeout(timeout);
    } on TimeoutException {
      throw const ApiException(ApiErrorKind.timeout);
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
        429 || 503 => ApiErrorKind.unavailable, // the server explains why in `detail`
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

  /// Single-owner mode: trade the access key for a sign-in token.
  /// [name] and [language] are used only when the server creates the owner the first time.
  Future<AuthResult> ownerLogin({required String key, String? name, String language = 'bn'}) async {
    final body = await _send(() => _http.post(
          _uri('/auth/owner'),
          headers: _headers,
          body: jsonEncode({'key': key, 'name': ?name, 'language': language}),
        ));
    return _authResult(body);
  }

  Future<User> me() async {
    final body = await _send(() => _http.get(_uri('/auth/me'), headers: _headers));
    return User.fromJson(body as Map<String, dynamic>);
  }

  /// Change your name (or language) on the server.
  Future<User> updateProfile({String? name, String? language}) async {
    final body = await _send(() => _http.patch(_uri('/auth/me'),
        headers: _headers, body: jsonEncode({'name': ?name, 'language': ?language})));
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
    String? dueTime, // "12:20"
  }) async {
    final body = await _send(() => _http.post(
          _uri('/tasks'),
          headers: _headers,
          body: jsonEncode({
            'title': title,
            'priority': priority.name,
            'due_date': dueDate == null ? null : isoDate(dueDate),
            'due_time': dueDate == null ? null : dueTime,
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
    String? dueTime,
    bool clearDueTime = false,
    bool? isDone,
  }) async {
    final changes = <String, dynamic>{
      'title': ?title, // '?' = only add this key when title is not null
      if (priority != null) 'priority': priority.name,
      if (dueDate != null) 'due_date': isoDate(dueDate),
      if (clearDueDate) 'due_date': null,
      'due_time': ?dueTime,
      if (clearDueTime) 'due_time': null,
      'is_done': ?isDone,
    };
    final body = await _send(() =>
        _http.patch(_uri('/tasks/$id'), headers: _headers, body: jsonEncode(changes)));
    return Task.fromJson(body as Map<String, dynamic>);
  }

  Future<void> deleteTask(String id) async {
    await _send(() => _http.delete(_uri('/tasks/$id'), headers: _headers));
  }

  // ---------- Money ----------

  Future<List<Category>> listCategories() async {
    final body = await _send(() => _http.get(_uri('/categories'), headers: _headers));
    return (body as List).map((j) => Category.fromJson(j as Map<String, dynamic>)).toList();
  }

  Future<List<MoneyRecord>> listMoney(DateTime month) async {
    final body = await _send(() =>
        _http.get(_uri('/transactions?month=${monthParam(month)}'), headers: _headers));
    return (body as List).map((j) => MoneyRecord.fromJson(j as Map<String, dynamic>)).toList();
  }

  Future<MonthSummary> monthSummary(DateTime month) async {
    final body = await _send(() =>
        _http.get(_uri('/transactions/summary?month=${monthParam(month)}'), headers: _headers));
    return MonthSummary.fromJson(body as Map<String, dynamic>);
  }

  /// [amount] is the cleaned text from [parseAmount], e.g. "450" or "99.5".
  Future<MoneyRecord> createMoney({
    required MoneyType type,
    required String amount,
    required String categoryId,
    required DateTime date,
    String? note,
  }) async {
    final body = await _send(() => _http.post(
          _uri('/transactions'),
          headers: _headers,
          body: jsonEncode({
            'type': type.name,
            'amount': amount,
            'category_id': categoryId,
            'date': isoDate(date),
            'note': note,
          }),
        ));
    return MoneyRecord.fromJson(body as Map<String, dynamic>);
  }

  Future<MoneyRecord> updateMoney(
    String id, {
    required MoneyType type,
    required String amount,
    required String categoryId,
    required DateTime date,
    String? note,
  }) async {
    final body = await _send(() => _http.patch(
          _uri('/transactions/$id'),
          headers: _headers,
          body: jsonEncode({
            'type': type.name,
            'amount': amount,
            'category_id': categoryId,
            'date': isoDate(date),
            'note': note,
          }),
        ));
    return MoneyRecord.fromJson(body as Map<String, dynamic>);
  }

  Future<void> deleteMoney(String id) async {
    await _send(() => _http.delete(_uri('/transactions/$id'), headers: _headers));
  }

  Future<List<Budget>> listBudgets(DateTime month) async {
    final body = await _send(() =>
        _http.get(_uri('/budgets?month=${monthParam(month)}'), headers: _headers));
    return (body as List).map((j) => Budget.fromJson(j as Map<String, dynamic>)).toList();
  }

  /// Creates the budget, or changes it if that category already has one this month.
  Future<Budget> setBudget({
    required String categoryId,
    required DateTime month,
    required String amount,
  }) async {
    final body = await _send(() => _http.put(
          _uri('/budgets'),
          headers: _headers,
          body: jsonEncode(
              {'category_id': categoryId, 'month': monthParam(month), 'amount': amount}),
        ));
    return Budget.fromJson(body as Map<String, dynamic>);
  }

  Future<void> deleteBudget(String id) async {
    await _send(() => _http.delete(_uri('/budgets/$id'), headers: _headers));
  }

  // ---------- Insights ----------

  /// Income and expense for the last [months] months, oldest first.
  Future<List<MonthTotals>> trend({int months = 6}) async {
    final body = await _send(
        () => _http.get(_uri('/transactions/trend?months=$months'), headers: _headers));
    return (body as List).map((j) => MonthTotals.fromJson(j as Map<String, dynamic>)).toList();
  }

  // ---------- AI assistant ----------

  Future<ChatReply> chat(String message) async {
    final body = await _send(
      () => _http.post(_uri('/assistant/chat'),
          headers: _headers, body: jsonEncode({'message': message})),
      timeout: const Duration(seconds: 120), // the AI can take a while to think
    );
    final map = body as Map<String, dynamic>;
    return ChatReply(map['reply'] as String, [
      for (final p in map['proposals'] as List) Proposal(Map<String, dynamic>.from(p as Map)),
    ]);
  }

  Future<List<ChatItem>> chatHistory() async {
    final body = await _send(() => _http.get(_uri('/assistant/history'), headers: _headers));
    return [
      for (final m in body as List)
        ChatItem(fromUser: m['role'] == 'user', text: m['content'] as String),
    ];
  }

  Future<void> clearChat() async {
    await _send(() => _http.delete(_uri('/assistant/history'), headers: _headers));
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
