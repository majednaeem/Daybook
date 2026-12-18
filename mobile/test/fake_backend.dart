import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Size;
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nbot_ai/core/api_client.dart';
import 'package:nbot_ai/core/reminders.dart';

String monthParamOf(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

const fakeUser = {
  'id': '1b0e2c55-0000-4000-8000-000000000001',
  'name': 'Naeem',
  'email': 'naeem@example.com',
  'language': 'en',
  'created_at': '2026-12-18T10:00:00Z',
};

/// A fake backend in single-owner mode: access key "the-owner-key", token "good-token".
class FakeBackend {
  bool up = true;
  String ownerKey = 'the-owner-key';
  String? ownerName;
  String? ownerLanguage;


  // ---------- tasks ----------
  final tasks = <Map<String, dynamic>>[];
  Map<String, dynamic>? lastTaskBody;
  Map<String, dynamic> me = Map.of(fakeUser);
  int _nextId = 1;

  Map<String, dynamic> addTask(String title,
      {String priority = 'medium', String? due, String? time, bool done = false}) {
    final t = {
      'id': 'task-${_nextId++}',
      'title': title,
      'priority': priority,
      'due_date': due,
      'due_time': due == null || time == null ? null : '$time:00',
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
      lastTaskBody = b;
      return _json(201,
          addTask(b['title'] as String, priority: b['priority'] as String, due: b['due_date'] as String?, time: b['due_time'] as String?));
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


  // ---------- money ----------
  final categories = [
    {'id': 'c-food', 'name_en': 'Food', 'name_bn': 'খাবার', 'type': 'expense', 'is_built_in': true},
    {'id': 'c-transport', 'name_en': 'Transport', 'name_bn': 'যাতায়াত', 'type': 'expense', 'is_built_in': true},
    {'id': 'c-salary', 'name_en': 'Salary', 'name_bn': 'বেতন', 'type': 'income', 'is_built_in': true},
  ];
  final records = <Map<String, dynamic>>[];
  final budgets = <Map<String, dynamic>>[];

  Map<String, dynamic> _category(String id) => categories.firstWhere((c) => c['id'] == id);

  Map<String, dynamic> addRecord(String type, String amount, String categoryId, String date, {String? note}) {
    final c = _category(categoryId);
    final r = {
      'id': 'm-${_nextId++}',
      'type': type,
      'amount': double.parse(amount).toStringAsFixed(2),
      'date': date,
      'note': note,
      'category_id': categoryId,
      'category_en': c['name_en'],
      'category_bn': c['name_bn'],
    };
    records.add(r);
    return r;
  }

  String _sum(Iterable<Map<String, dynamic>> rs) =>
      rs.fold<double>(0, (t, r) => t + double.parse(r['amount'] as String)).toStringAsFixed(2);

  Iterable<Map<String, dynamic>> _inMonth(String month) =>
      records.where((r) => (r['date'] as String).startsWith(month));

  Map<String, dynamic> _budgetOut(Map<String, dynamic> b) {
    final spent = _sum(_inMonth(b['month'] as String)
        .where((r) => r['type'] == 'expense' && r['category_id'] == b['category_id']));
    final c = _category(b['category_id'] as String);
    return {
      ...b,
      'category_en': c['name_en'],
      'category_bn': c['name_bn'],
      'spent': spent,
      'remaining': (double.parse(b['amount'] as String) - double.parse(spent)).toStringAsFixed(2),
    };
  }

  http.Response? _handleMoney(http.Request r) {
    final path = r.url.path;
    final isMoney = path.endsWith('/categories') || path.contains('/transactions') || path.contains('/budgets');
    if (!isMoney) return null;
    if (r.headers['Authorization'] != 'Bearer good-token') return _json(401, {'detail': 'Not signed in'});
    final month = r.url.queryParameters['month'] ?? '';

    if (path.endsWith('/categories')) return _json(200, categories);
    if (path.endsWith('/transactions/summary')) {
      final rs = _inMonth(month);
      final income = _sum(rs.where((x) => x['type'] == 'income'));
      final expense = _sum(rs.where((x) => x['type'] == 'expense'));
      return _json(200, {
        'month': month,
        'income': income,
        'expense': expense,
        'balance': (double.parse(income) - double.parse(expense)).toStringAsFixed(2),
        'expense_by_category': [
          for (final c in categories.where((c) => c['type'] == 'expense'))
            if (rs.any((x) => x['category_id'] == c['id']))
              {
                'category_id': c['id'],
                'category_en': c['name_en'],
                'category_bn': c['name_bn'],
                'total': _sum(rs.where((x) => x['category_id'] == c['id'])),
              },
        ]..sort((a, b) => double.parse(b['total'] as String).compareTo(double.parse(a['total'] as String))),
      });
    }
    if (path.endsWith('/transactions/trend')) {
      final now = DateTime.now();
      return _json(200, [
        for (var i = 5; i >= 0; i--)
          () {
            final m = monthParamOf(DateTime(now.year, now.month - i));
            final rs = _inMonth(m);
            return {
              'month': m,
              'income': _sum(rs.where((x) => x['type'] == 'income')),
              'expense': _sum(rs.where((x) => x['type'] == 'expense')),
            };
          }(),
      ]);
    }
    if (path.endsWith('/transactions') && r.method == 'GET') return _json(200, _inMonth(month).toList());
    if (path.endsWith('/transactions') && r.method == 'POST') {
      final b = jsonDecode(r.body) as Map<String, dynamic>;
      return _json(201, addRecord(b['type'] as String, b['amount'] as String, b['category_id'] as String,
          b['date'] as String, note: b['note'] as String?));
    }
    if (path.contains('/transactions/')) {
      final i = records.indexWhere((x) => x['id'] == path.split('/').last);
      if (i < 0) return _json(404, {'detail': 'Transaction not found'});
      if (r.method == 'DELETE') {
        records.removeAt(i);
        return http.Response('', 204);
      }
      final b = jsonDecode(r.body) as Map<String, dynamic>;
      final old = records[i];
      records.removeAt(i);
      final updated = addRecord(b['type'] as String, b['amount'] as String, b['category_id'] as String,
          b['date'] as String, note: b['note'] as String?);
      updated['id'] = old['id'];
      return _json(200, updated);
    }
    if (path.endsWith('/budgets') && r.method == 'GET') {
      return _json(200, budgets.where((b) => b['month'] == month).map(_budgetOut).toList());
    }
    if (path.endsWith('/budgets') && r.method == 'PUT') {
      final b = jsonDecode(r.body) as Map<String, dynamic>;
      budgets.removeWhere((x) => x['month'] == b['month'] && x['category_id'] == b['category_id']);
      final budget = {
        'id': 'b-${_nextId++}',
        'month': b['month'],
        'category_id': b['category_id'],
        'amount': double.parse(b['amount'] as String).toStringAsFixed(2),
      };
      budgets.add(budget);
      return _json(200, _budgetOut(budget));
    }
    if (path.contains('/budgets/') && r.method == 'DELETE') {
      budgets.removeWhere((b) => b['id'] == path.split('/').last);
      return http.Response('', 204);
    }
    return _json(405, {'detail': 'Method not allowed'});
  }

  // ---------- assistant ----------
  final chat = <Map<String, dynamic>>[];

  /// What the next chat reply will be. Set it in a test.
  Map<String, dynamic> nextReply = {'reply': 'Hi!', 'proposals': <Object>[]};

  /// Set to make /assistant/chat fail like a server without an API key.
  bool assistantOff = false;

  http.Response? _handleAssistant(http.Request r) {
    final path = r.url.path;
    if (!path.contains('/assistant')) return null;
    if (path.endsWith('/history') && r.method == 'GET') return _json(200, chat);
    if (path.endsWith('/history') && r.method == 'DELETE') {
      chat.clear();
      return http.Response('', 204);
    }
    if (assistantOff) {
      return _json(503, {'detail': 'AI assistant is not set up. Add ANTHROPIC_API_KEY to backend/.env and restart the server.'});
    }
    final message = (jsonDecode(r.body) as Map<String, dynamic>)['message'];
    chat
      ..add({'role': 'user', 'content': message})
      ..add({'role': 'assistant', 'content': nextReply['reply']});
    return _json(200, nextReply);
  }

  http.Response _json(int code, Object body) =>
      http.Response(jsonEncode(body), code, headers: {'content-type': 'application/json'});

  Future<http.Response> handle(http.Request r) async {
    if (!up) throw http.ClientException('connection refused');
    final path = r.url.path;
    if (path.endsWith('/health')) return _json(200, {'status': 'ok'});
    final taskResponse = _handleTasks(r);
    if (taskResponse != null) return taskResponse;
    final assistantResponse = _handleAssistant(r);
    if (assistantResponse != null) return assistantResponse;
    final moneyResponse = _handleMoney(r);
    if (moneyResponse != null) return moneyResponse;
    if (path.endsWith('/auth/me')) {
      if (r.headers['Authorization'] != 'Bearer good-token') return _json(401, {'detail': 'Not signed in'});
      if (r.method == 'PATCH') me = {...me, ...(jsonDecode(r.body) as Map<String, dynamic>)};
      return _json(200, me);
    }
    if (path.endsWith('/auth/owner')) {
      final body = jsonDecode(r.body) as Map<String, dynamic>;
      if (body['key'] != ownerKey) return _json(401, {'detail': 'Wrong access key'});
      ownerName ??= (body['name'] as String?)?.isNotEmpty == true ? body['name'] as String : 'Owner';
      ownerLanguage ??= body['language'] as String? ?? 'bn';
      return _json(200, {
        'access_token': 'good-token',
        'user': {...fakeUser, 'name': ownerName, 'language': ownerLanguage},
      });
    }
    return _json(404, {'detail': 'Not Found'});
  }

  ApiClient client() => ApiClient(baseUrl: 'http://test', httpClient: MockClient(handle));
}


/// Tests run on a phone-sized screen (390 × 844), like the real app.
void usePhoneScreen(WidgetTester tester) {
  Reminders.enabled = false; // no phone in tests
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}
