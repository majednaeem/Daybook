import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:nbot_ai/app.dart';
import 'package:nbot_ai/core/api_client.dart';
import 'package:nbot_ai/core/token_store.dart';

const _user = {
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

  http.Response _json(int code, Object body) =>
      http.Response(jsonEncode(body), code, headers: {'content-type': 'application/json'});

  Future<http.Response> handle(http.Request r) async {
    if (!up) throw http.ClientException('connection refused');
    final path = r.url.path;
    if (path.endsWith('/health')) return _json(200, {'status': 'ok'});
    if (path.endsWith('/auth/me')) {
      return r.headers['Authorization'] == 'Bearer good-token'
          ? _json(200, _user)
          : _json(401, {'detail': 'Not signed in'});
    }
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    if (path.endsWith('/auth/login')) {
      final ok = registered.contains(body['email']) && body['password'] == 'secret123';
      return ok
          ? _json(200, {'access_token': 'good-token', 'user': _user})
          : _json(401, {'detail': 'Wrong email or password'});
    }
    if (path.endsWith('/auth/register')) {
      if (registered.contains(body['email'])) {
        return _json(409, {'detail': 'An account with this email already exists'});
      }
      registered.add(body['email'] as String);
      return _json(201, {
        'access_token': 'good-token',
        'user': {..._user, 'name': body['name'], 'email': body['email'], 'language': body['language']},
      });
    }
    return _json(404, {'detail': 'Not Found'});
  }

  ApiClient client() => ApiClient(baseUrl: 'http://test', httpClient: MockClient(handle));
}

Future<void> _start(WidgetTester tester, FakeBackend backend, TokenStore store) async {
  await tester.pumpWidget(NbotApp(apiClient: backend.client(), tokenStore: store));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('signed-out user sees sign in; good password opens the tabs', (tester) async {
    final store = MemoryTokenStore();
    await _start(tester, FakeBackend(), store);

    expect(find.byKey(const Key('submit')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('email')), 'naeem@example.com');
    await tester.enterText(find.byKey(const Key('password')), 'secret123');
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();

    expect(find.text('Hello, Naeem'), findsOneWidget);
    expect(find.text('Server connected'), findsOneWidget);
    expect(await store.read(), 'good-token');
    for (final label in ['Home', 'Tasks', 'Finance', 'Insights', 'AI Assistant']) {
      expect(find.widgetWithText(NavigationDestination, label), findsOneWidget);
    }
  });

  testWidgets('wrong password shows an error and stays on sign in', (tester) async {
    await _start(tester, FakeBackend(), MemoryTokenStore());
    await tester.enterText(find.byKey(const Key('email')), 'naeem@example.com');
    await tester.enterText(find.byKey(const Key('password')), 'wrong-pass');
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();
    expect(find.text('Wrong email or password'), findsOneWidget);
  });

  testWidgets('sign in form validates before calling the server', (tester) async {
    await _start(tester, FakeBackend(), MemoryTokenStore());
    await tester.enterText(find.byKey(const Key('email')), 'not-an-email');
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
  });

  testWidgets('saved token skips sign in; sign out returns to it', (tester) async {
    final store = MemoryTokenStore('good-token');
    await _start(tester, FakeBackend(), store);
    expect(find.text('Hello, Naeem'), findsOneWidget);

    await tester.tap(find.byKey(const Key('account-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sign-out')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('submit')), findsOneWidget);
    expect(await store.read(), isNull);
  });

  testWidgets('expired token is cleared and sign in is shown', (tester) async {
    final store = MemoryTokenStore('expired-token');
    await _start(tester, FakeBackend(), store);
    expect(find.byKey(const Key('submit')), findsOneWidget);
    expect(await store.read(), isNull);
  });

  testWidgets('server down at start shows retry and keeps the token', (tester) async {
    final backend = FakeBackend()..up = false;
    final store = MemoryTokenStore('good-token');
    await _start(tester, backend, store);
    expect(find.text('Server not reachable'), findsOneWidget);
    expect(await store.read(), 'good-token');

    backend.up = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Naeem'), findsOneWidget);
  });

  testWidgets('sign up in Bengali creates an account and opens the app in Bengali', (tester) async {
    await _start(tester, FakeBackend(), MemoryTokenStore());
    await tester.tap(find.byKey(const Key('language-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('go-sign-up')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('name')), 'নাঈম');
    await tester.enterText(find.byKey(const Key('email')), 'new@example.com');
    await tester.enterText(find.byKey(const Key('password')), 'secret123');
    await tester.enterText(find.byKey(const Key('confirm')), 'secret123');
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();

    expect(find.text('হ্যালো, নাঈম'), findsOneWidget);
    expect(find.widgetWithText(NavigationDestination, 'কাজ'), findsOneWidget);
  });

  testWidgets('sign up with a taken email shows a clear error', (tester) async {
    await _start(tester, FakeBackend(), MemoryTokenStore());
    await tester.tap(find.byKey(const Key('go-sign-up')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name')), 'Naeem');
    await tester.enterText(find.byKey(const Key('email')), 'naeem@example.com');
    await tester.enterText(find.byKey(const Key('password')), 'secret123');
    await tester.enterText(find.byKey(const Key('confirm')), 'different1');
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();
    expect(find.text("Passwords don't match"), findsOneWidget);

    await tester.enterText(find.byKey(const Key('confirm')), 'secret123');
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();
    expect(find.text('An account with this email already exists'), findsOneWidget);
  });
}
