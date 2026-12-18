import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nbot_ai/core/api_client.dart';

const fakeUser = {
  'id': '1b0e2c55-0000-4000-8000-000000000001',
  'name': 'Naeem',
  'email': 'naeem@example.com',
  'language': 'en',
  'created_at': '2026-12-18T10:00:00Z',
};

/// A fake backend: one registered user, password "secret123", token "good-token".
class FakeBackend {
  bool up = true;
  final registered = <String>{'naeem@example.com'};


  // ---------- tasks ----------
  final tasks = <Map<String, dynamic>>[];
  int _nextId = 1;

  Map<String, dynamic> addTask(String title, {String priority = 'medium', String? due, bool done = false}) {
    final t = {
      'id': 'task-${_nextId++}',
      'title': title,
      'priority': priority,
      'due_date': due,
      'is_done': done,
      'created_at': '2026-12-18T10:00:00Z',
    };
    tasks.add(t);
    return t;
  }

  http.Response? _handleTasks(http.Request r) {
    final path = r.url.path;
    if (!path.contains('/tasks')) return null;
    if (r.headers['Authorization'] != 'Bearer good-token') return _json(401, {'detail': 'Not signed in'});
    if (path.endsWith('/tasks') && r.method == 'GET') {
      final done = r.url.queryParameters['done'];
      final list = done == null ? tasks : tasks.where((t) => '${t['is_done']}' == done).toList();
      return _json(200, list);
    }
    if (path.endsWith('/tasks') && r.method == 'POST') {
      final b = jsonDecode(r.body) as Map<String, dynamic>;
      return _json(201, addTask(b['title'] as String, priority: b['priority'] as String, due: b['due_date'] as String?));
    }
    final id = path.split('/').last;
    final i = tasks.indexWhere((t) => t['id'] == id);
    if (i < 0) return _json(404, {'detail': 'Task not found'});
    if (r.method == 'PATCH') {
      tasks[i] = {...tasks[i], ...(jsonDecode(r.body) as Map<String, dynamic>)};
      return _json(200, tasks[i]);
    }
    if (r.method == 'DELETE') {
      tasks.removeAt(i);
      return http.Response('', 204);
    }
    return _json(405, {'detail': 'Method not allowed'});
  }

  http.Response _json(int code, Object body) =>
      http.Response(jsonEncode(body), code, headers: {'content-type': 'application/json'});

  Future<http.Response> handle(http.Request r) async {
    if (!up) throw http.ClientException('connection refused');
    final path = r.url.path;
    if (path.endsWith('/health')) return _json(200, {'status': 'ok'});
    final taskResponse = _handleTasks(r);
    if (taskResponse != null) return taskResponse;
    if (path.endsWith('/auth/me')) {
      return r.headers['Authorization'] == 'Bearer good-token'
          ? _json(200, fakeUser)
          : _json(401, {'detail': 'Not signed in'});
    }
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    if (path.endsWith('/auth/login')) {
      final ok = registered.contains(body['email']) && body['password'] == 'secret123';
      return ok
          ? _json(200, {'access_token': 'good-token', 'user': fakeUser})
          : _json(401, {'detail': 'Wrong email or password'});
    }
    if (path.endsWith('/auth/register')) {
      if (registered.contains(body['email'])) {
        return _json(409, {'detail': 'An account with this email already exists'});
      }
      registered.add(body['email'] as String);
      return _json(201, {
        'access_token': 'good-token',
        'user': {...fakeUser, 'name': body['name'], 'email': body['email'], 'language': body['language']},
      });
    }
    return _json(404, {'detail': 'Not Found'});
  }

  ApiClient client() => ApiClient(baseUrl: 'http://test', httpClient: MockClient(handle));
}

