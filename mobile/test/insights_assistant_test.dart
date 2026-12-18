import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:nbot_ai/app.dart';
import 'package:nbot_ai/core/formatting.dart';
import 'package:nbot_ai/core/token_store.dart';
import 'package:nbot_ai/screens/settings/server_dialog.dart';

import 'fake_backend.dart';

final _today = isoDate(DateTime.now());

Future<FakeBackend> _start(WidgetTester tester, {void Function(FakeBackend)? setup, String? tab}) async {
  final backend = FakeBackend();
  setup?.call(backend);
  usePhoneScreen(tester);
  await tester.pumpWidget(DayBookApp(apiClient: backend.client(), tokenStore: MemoryTokenStore('good-token')));
  await tester.pumpAndSettle();
  if (tab == 'Insights') {
    await tester.tap(find.byKey(const Key('tab-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-insights')));
    await tester.pumpAndSettle();
  } else if (tab != null) {
    const tabs = {'Home': 0, 'Tasks': 1, 'Finance': 2, 'AI Assistant': 3};
    await tester.tap(find.byKey(Key('tab-${tabs[tab]}')));
    await tester.pumpAndSettle();
  }
  return backend;
}

void main() {
  testWidgets('home shows today tasks and this month money, and reloads when opened again', (tester) async {
    final backend = await _start(tester, setup: (b) {
      b.addTask('Pay rent', due: _today);
      b.addTask('Later task', due: '2999-01-01');
      b.addRecord('expense', '300', 'c-food', _today);
    });
    expect(find.text('Pay rent'), findsOneWidget);
    expect(find.text('Later task'), findsNothing);
    expect(find.byKey(const Key('home-summary')), findsOneWidget);
    expect(find.text('৳300'), findsWidgets);

    backend.addRecord('expense', '200', 'c-food', _today);
    await tester.tap(find.byKey(const Key('tab-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tab-0')));
    await tester.pumpAndSettle();
    expect(find.text('৳500'), findsWidgets);
  });

  testWidgets('insights shows category bars and the 6-month chart', (tester) async {
    await _start(tester, tab: 'Insights', setup: (b) {
      b.addRecord('expense', '300', 'c-food', _today);
      b.addRecord('expense', '100', 'c-transport', _today);
      b.addRecord('income', '1000', 'c-salary', _today);
    });
    expect(find.byKey(const Key('cat-bar-Food')), findsOneWidget);
    expect(find.text('75% of spending'), findsOneWidget);
    expect(find.text('25% of spending'), findsOneWidget);
    expect(find.byKey(const Key('trend-5')), findsOneWidget);
    // This month is picked at first and shows exact numbers.
    expect(find.text('Income: ৳1,000'), findsOneWidget);
    expect(find.text('Expense: ৳400'), findsOneWidget);
    await tester.tap(find.byKey(const Key('trend-4')));
    await tester.pumpAndSettle();
    expect(find.text('Expense: ৳0'), findsOneWidget);
  });

  testWidgets('insights with no spending says so', (tester) async {
    await _start(tester, tab: 'Insights');
    expect(find.byKey(const Key('no-spending')), findsOneWidget);
  });

  testWidgets('assistant reply with a suggestion is saved only after tapping Save', (tester) async {
    final backend = await _start(tester, tab: 'AI Assistant', setup: (b) {
      b.nextReply = {
        'reply': 'Check the card and tap Save.',
        'proposals': [
          {
            'kind': 'transaction',
            'type': 'expense',
            'amount': '120.00',
            'category_id': 'c-transport',
            'category_en': 'Transport',
            'category_bn': 'যাতায়াত',
            'date': _today,
            'note': 'rickshaw',
          },
        ],
      };
    });
    await tester.enterText(find.byKey(const Key('chat-input')), 'add 120 rickshaw');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pumpAndSettle();

    expect(find.text('add 120 rickshaw'), findsOneWidget);
    expect(find.text('Check the card and tap Save.'), findsOneWidget);
    expect(find.text('Expense: ৳120'), findsOneWidget);
    expect(backend.records, isEmpty); // nothing saved yet

    await tester.tap(find.byKey(const Key('proposal-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('proposal-saved')), findsOneWidget);
    expect(backend.records.single['amount'], '120.00');
    expect(backend.records.single['note'], 'rickshaw');
  });

  testWidgets('assistant task suggestion can be declined', (tester) async {
    final backend = await _start(tester, tab: 'AI Assistant', setup: (b) {
      b.nextReply = {
        'reply': 'Here is a task.',
        'proposals': [
          {'kind': 'task', 'title': 'Pay rent', 'priority': 'high', 'due_date': null},
        ],
      };
    });
    await tester.enterText(find.byKey(const Key('chat-input')), 'remind me to pay rent');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pumpAndSettle();
    expect(find.text('New task: Pay rent'), findsOneWidget);
    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();
    expect(find.text('Not saved'), findsOneWidget);
    expect(backend.tasks, isEmpty);
  });

  testWidgets('assistant without API key shows the server message and keeps the text', (tester) async {
    await _start(tester, tab: 'AI Assistant', setup: (b) => b.assistantOff = true);
    await tester.enterText(find.byKey(const Key('chat-input')), 'hello');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pumpAndSettle();
    expect(find.textContaining('ANTHROPIC_API_KEY'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('chat-input'))).controller!.text, 'hello');
  });

  testWidgets('chat history loads and can be cleared', (tester) async {
    final backend = await _start(tester, tab: 'AI Assistant', setup: (b) {
      b.chat.addAll([
        {'role': 'user', 'content': 'old question'},
        {'role': 'assistant', 'content': 'old answer'},
      ]);
    });
    expect(find.text('old answer'), findsOneWidget);
    await tester.tap(find.byKey(const Key('clear-chat')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('old answer'), findsNothing);
    expect(backend.chat, isEmpty);
  });

  testWidgets('server address can be changed on the setup screen and is remembered', (tester) async {
    final backend = FakeBackend();
    final store = MemoryTokenStore();
    final api = backend.client();
    usePhoneScreen(tester);
  await tester.pumpWidget(DayBookApp(apiClient: api, tokenStore: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('change-server')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('server-field')), 'not a url ::');
    await tester.tap(find.byKey(const Key('server-save')));
    await tester.pumpAndSettle();
    expect(find.text('Start with http:// or https://'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('server-field')), '192.168.0.105:8000/');
    await tester.tap(find.byKey(const Key('server-save')));
    await tester.pumpAndSettle();
    expect(api.baseUrl, 'http://192.168.0.105:8000');
    expect(store.serverUrl, 'http://192.168.0.105:8000');
    expect(find.textContaining('192.168.0.105'), findsOneWidget);
  });

  test('cleanServerAddress', () {
    expect(cleanServerAddress(' https://nbot.example.com/ '), 'https://nbot.example.com');
    expect(cleanServerAddress('10.0.0.5:8000'), 'http://10.0.0.5:8000');
    expect(cleanServerAddress(''), isNull);
    expect(cleanServerAddress('ftp://x'), isNull);
  });
}
