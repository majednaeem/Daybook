import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:nbot_ai/app.dart';
import 'package:nbot_ai/core/token_store.dart';

import 'fake_backend.dart';

Future<FakeBackend> _openTasks(WidgetTester tester, [void Function(FakeBackend)? setup]) async {
  final backend = FakeBackend();
  setup?.call(backend);
  usePhoneScreen(tester);
  await tester.pumpWidget(DayBookApp(apiClient: backend.client(), tokenStore: MemoryTokenStore('good-token')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('tab-1')));
  await tester.pumpAndSettle();
  return backend;
}

void main() {
  testWidgets('empty list shows a hint', (tester) async {
    await _openTasks(tester);
    expect(find.text('Nothing to do. Tap + to add a task.'), findsOneWidget);
  });

  testWidgets('shows open tasks with priority', (tester) async {
    await _openTasks(tester, (b) {
      b.addTask('Buy rice', priority: 'high');
      b.addTask('Old finished', done: true);
    });
    expect(find.text('Buy rice'), findsOneWidget);
    expect(find.text('High'), findsOneWidget);
    expect(find.text('Old finished'), findsNothing);

    await tester.tap(find.text('Done').first);
    await tester.pumpAndSettle();
    expect(find.text('Old finished'), findsOneWidget);
    expect(find.text('Buy rice'), findsNothing);
  });

  testWidgets('add a task with the big +', (tester) async {
    final backend = await _openTasks(tester);
    // On the Tasks tab, + opens the sheet on "Task".
    await tester.tap(find.byKey(const Key('add-button')));
    await tester.pumpAndSettle();

    // Saving an empty title is blocked
    await tester.tap(find.byKey(const Key('save-new')));
    await tester.pumpAndSettle();
    expect(find.text('Write a title'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('task-title')), 'Call mother');
    await tester.tap(find.byKey(const Key('priority-low')));
    await tester.tap(find.byKey(const Key('save-new')));
    await tester.pumpAndSettle();

    expect(find.text('Call mother'), findsOneWidget);
    expect(backend.tasks.single['priority'], 'low');
  });

  testWidgets('ticking a task moves it to Done', (tester) async {
    final backend = await _openTasks(tester, (b) => b.addTask('Pay bill'));
    final id = backend.tasks.single['id'];
    await tester.tap(find.byKey(Key('toggle-$id')));
    await tester.pumpAndSettle();

    expect(find.text('Pay bill'), findsNothing);
    expect(backend.tasks.single['is_done'], true);
  });

  testWidgets('edit a task title', (tester) async {
    final backend = await _openTasks(tester, (b) => b.addTask('Pay bil'));
    await tester.tap(find.text('Pay bil'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('task-title')), 'Pay electricity bill');
    await tester.tap(find.byKey(const Key('save-task')));
    await tester.pumpAndSettle();

    expect(find.text('Pay electricity bill'), findsOneWidget);
    expect(backend.tasks.single['title'], 'Pay electricity bill');
  });

  testWidgets('delete asks first, then removes the task', (tester) async {
    final backend = await _openTasks(tester, (b) => b.addTask('Temp'));
    await tester.tap(find.text('Temp'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-task')));
    await tester.pumpAndSettle();
    expect(find.text('Delete this task?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();
    expect(backend.tasks, isEmpty);
    expect(find.text('Nothing to do. Tap + to add a task.'), findsOneWidget);
  });

  testWidgets('overdue task is marked', (tester) async {
    await _openTasks(tester, (b) => b.addTask('Late one', due: '2020-01-01'));
    expect(find.textContaining('Overdue'), findsWidgets);
  });

  testWidgets('a task with a reminder time shows it', (tester) async {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final due = '${tomorrow.year}-${tomorrow.month.toString().padLeft(2, '0')}-${tomorrow.day.toString().padLeft(2, '0')}';
    await _openTasks(tester, (b) => b.addTask('Bus to class', due: due, time: '12:20'));
    expect(find.textContaining('12:20 PM'), findsOneWidget);
  });

  testWidgets('a new task from + is sent without a time unless one is picked', (tester) async {
    final backend = await _openTasks(tester);
    await tester.tap(find.byKey(const Key('add-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-time')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('task-title')), 'Read');
    await tester.tap(find.byKey(const Key('save-new')));
    await tester.pumpAndSettle();
    expect(backend.lastTaskBody!['due_time'], isNull);
  });

  testWidgets('the New task button on Home opens the sheet on Task', (tester) async {
    final backend = FakeBackend();
    usePhoneScreen(tester);
    await tester.pumpWidget(DayBookApp(apiClient: backend.client(), tokenStore: MemoryTokenStore('good-token')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-add-task')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-title')), findsOneWidget);
  });
}
