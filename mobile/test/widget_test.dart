import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:nbot_ai/app.dart';
import 'package:nbot_ai/core/token_store.dart';

import 'fake_backend.dart';

Future<void> _start(WidgetTester tester, FakeBackend backend, TokenStore store) async {
  usePhoneScreen(tester);
  await tester.pumpWidget(DayBookApp(apiClient: backend.client(), tokenStore: store));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('first launch asks for the access key once, then opens the tabs', (tester) async {
    final store = MemoryTokenStore();
    await _start(tester, FakeBackend(), store);

    // No email, no password: only the key (and an optional name).
    expect(find.byKey(const Key('owner-key')), findsOneWidget);
    expect(find.text('Email'), findsNothing);
    expect(find.text('Password'), findsNothing);

    await tester.enterText(find.byKey(const Key('owner-key')), ' the-owner-key ');
    await tester.enterText(find.byKey(const Key('owner-name')), 'Naeem');
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();

    expect(find.text('Hello, Naeem'), findsOneWidget);
    expect(find.text('Server connected'), findsOneWidget);
    expect(store.ownerKey, 'the-owner-key');
    expect(await store.read(), 'good-token');
    for (final label in ['Home', 'Tasks', 'Money', 'AI']) {
      expect(find.descendant(of: find.byKey(Key('tab-${['Home', 'Tasks', 'Money', 'AI'].indexOf(label)}')), matching: find.text(label)), findsOneWidget);
    }
    expect(find.byKey(const Key('add-button')), findsOneWidget);
    // No sign-out in single-owner mode.
    await tester.tap(find.byKey(const Key('account-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Sign out'), findsNothing);
  });

  testWidgets('wrong key shows an error and is not saved', (tester) async {
    final store = MemoryTokenStore();
    await _start(tester, FakeBackend(), store);
    await tester.enterText(find.byKey(const Key('owner-key')), 'wrong');
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();
    expect(find.text('Wrong access key'), findsOneWidget);
    expect(store.ownerKey, isNull);
  });

  testWidgets('empty key is checked before calling the server', (tester) async {
    await _start(tester, FakeBackend(), MemoryTokenStore());
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();
    expect(find.text('Enter the access key'), findsOneWidget);
  });

  testWidgets('saved token opens the app directly', (tester) async {
    await _start(tester, FakeBackend(), MemoryTokenStore('good-token'));
    expect(find.text('Hello, Naeem'), findsOneWidget);
  });

  testWidgets('expired token is renewed with the saved key, no screen shown', (tester) async {
    final store = MemoryTokenStore('expired-token', 'the-owner-key');
    await _start(tester, FakeBackend()..ownerName = 'Naeem'..ownerLanguage = 'en', store);
    expect(find.text('Hello, Naeem'), findsOneWidget);
    expect(await store.read(), 'good-token');
  });

  testWidgets('key changed on the server asks for it again', (tester) async {
    final store = MemoryTokenStore('expired-token', 'old-key');
    await _start(tester, FakeBackend(), store);
    expect(find.byKey(const Key('owner-key')), findsOneWidget);
    expect(store.ownerKey, isNull);
  });

  testWidgets('server down at start shows retry and keeps the token', (tester) async {
    final backend = FakeBackend()..up = false;
    final store = MemoryTokenStore('good-token', 'the-owner-key');
    await _start(tester, backend, store);
    expect(find.text('Server not reachable'), findsOneWidget);
    expect(await store.read(), 'good-token');

    backend.up = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Naeem'), findsOneWidget);
  });

  testWidgets('setup in Bengali opens the app in Bengali', (tester) async {
    final backend = FakeBackend();
    await _start(tester, backend, MemoryTokenStore());
    await tester.tap(find.byKey(const Key('language-toggle')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('owner-key')), 'the-owner-key');
    await tester.enterText(find.byKey(const Key('owner-name')), 'নাঈম');
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();

    expect(backend.ownerLanguage, 'bn');
    expect(find.text('হ্যালো, নাঈম'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('tab-1')), matching: find.text('কাজ')), findsOneWidget);
  });

  testWidgets('change your name from the menu', (tester) async {
    final backend = FakeBackend();
    await _start(tester, backend, MemoryTokenStore('good-token'));
    await tester.tap(find.byKey(const Key('account-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('name-menu')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name-field')), 'Naeem Islam');
    await tester.tap(find.byKey(const Key('name-save')));
    await tester.pumpAndSettle();
    expect(backend.me['name'], 'Naeem Islam');
    expect(find.text('Hello, Naeem Islam'), findsOneWidget);
  });
}
