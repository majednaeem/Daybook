import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:nbot_ai/app.dart';
import 'package:nbot_ai/core/formatting.dart';
import 'package:nbot_ai/core/token_store.dart';

import 'fake_backend.dart';

final _thisMonth = monthParam(DateTime.now());
final _today = isoDate(DateTime.now());

Future<FakeBackend> _openFinance(WidgetTester tester, [void Function(FakeBackend)? setup]) async {
  final backend = FakeBackend();
  setup?.call(backend);
  usePhoneScreen(tester);
  await tester.pumpWidget(DayBookApp(apiClient: backend.client(), tokenStore: MemoryTokenStore('good-token')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('tab-2')));
  await tester.pumpAndSettle();
  return backend;
}

void main() {
  testWidgets('shows this month totals and transactions', (tester) async {
    await _openFinance(tester, (b) {
      b.addRecord('income', '50000', 'c-salary', _today);
      b.addRecord('expense', '1250.5', 'c-food', _today, note: 'lunch');
    });
    expect(find.text('৳50,000'), findsWidgets);
    expect(find.byKey(const Key('sum-expense')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('sum-expense'))).data, '৳1,250.50');
    expect(tester.widget<Text>(find.byKey(const Key('sum-balance'))).data, '৳48,749.50');
    expect(find.text('−৳1,250.50'), findsOneWidget);
    expect(find.textContaining('lunch'), findsOneWidget);
  });

  testWidgets('add an expense with the + keypad; missing amount or category is blocked', (tester) async {
    final backend = await _openFinance(tester);
    expect(find.text('No transactions this month. Tap + to add one.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('add-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save-new')));
    await tester.pumpAndSettle();
    expect(find.text('Enter an amount above 0, like 450 or 99.50'), findsOneWidget);

    for (final k in ['4', '5', '0']) {
      await tester.tap(find.byKey(Key('key-$k')));
    }
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const Key('add-amount'))).data, '450');
    await tester.tap(find.byKey(const Key('save-new')));
    await tester.pumpAndSettle();
    expect(find.text('Choose a category'), findsOneWidget);

    await tester.tap(find.byKey(const Key('cat-Food')));
    await tester.enterText(find.byKey(const Key('add-note')), 'lunch');
    await tester.tap(find.byKey(const Key('save-new')));
    await tester.pumpAndSettle();

    expect(backend.records.single['amount'], '450.00');
    expect(backend.records.single['category_id'], 'c-food');
    expect(backend.records.single['note'], 'lunch');
    expect(find.text('−৳450'), findsOneWidget);
  });

  testWidgets('keypad: backspace, one dot, two decimals', (tester) async {
    await _openFinance(tester);
    await tester.tap(find.byKey(const Key('add-button')));
    await tester.pumpAndSettle();
    for (final k in ['.', '1', '2', 'back', '.', '5', '.', '0', '9']) {
      await tester.tap(find.byKey(Key('key-$k')));
    }
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const Key('add-amount'))).data, '1.50');
  });

  testWidgets('income only offers income categories', (tester) async {
    await _openFinance(tester);
    await tester.tap(find.byKey(const Key('add-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('mode-income')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cat-Salary')), findsOneWidget);
    expect(find.byKey(const Key('cat-Food')), findsNothing);
  });

  testWidgets('search and filter the list', (tester) async {
    await _openFinance(tester, (b) {
      b.addRecord('expense', '100', 'c-food', _today, note: 'rice');
      b.addRecord('income', '1000', 'c-salary', _today);
    });
    await tester.tap(find.byKey(const Key('filter-income')));
    await tester.pumpAndSettle();
    expect(find.text('−৳100'), findsNothing);
    expect(find.text('+৳1,000'), findsOneWidget);
    await tester.tap(find.byKey(const Key('filter-all')));
    await tester.enterText(find.byKey(const Key('money-search')), 'ric');
    await tester.pumpAndSettle();
    expect(find.text('−৳100'), findsOneWidget);
    expect(find.text('+৳1,000'), findsNothing);
  });

  testWidgets('edit and delete a transaction', (tester) async {
    final backend = await _openFinance(tester, (b) => b.addRecord('expense', '100', 'c-food', _today));
    await tester.tap(find.text('−৳100'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('money-amount')), '120');
    await tester.tap(find.byKey(const Key('save-money')));
    await tester.pumpAndSettle();
    expect(backend.records.single['amount'], '120.00');

    await tester.tap(find.text('−৳120'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-money')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();
    expect(backend.records, isEmpty);
  });

  testWidgets('month switcher loads another month', (tester) async {
    await _openFinance(tester, (b) => b.addRecord('expense', '100', 'c-food', _today));
    expect(find.text('−৳100'), findsOneWidget);
    await tester.tap(find.byKey(const Key('prev-month')));
    await tester.pumpAndSettle();
    expect(find.text('−৳100'), findsNothing);
    await tester.tap(find.byKey(const Key('next-month')));
    await tester.pumpAndSettle();
    expect(find.text('−৳100'), findsOneWidget);
  });

  testWidgets('budget shows spending and goes red when over', (tester) async {
    final backend = await _openFinance(tester, (b) {
      b.addRecord('expense', '5200', 'c-food', _today);
      b.budgets.add({'id': 'b-1', 'month': _thisMonth, 'category_id': 'c-food', 'amount': '5000.00'});
    });
    await tester.tap(find.text('Budgets'));
    await tester.pumpAndSettle();
    expect(find.text('৳200 over'), findsOneWidget);
    expect(find.text('৳5,200 of ৳5,000'), findsOneWidget);

    // Raise the limit
    await tester.tap(find.text('৳200 over'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('budget-amount')), '6000');
    await tester.tap(find.byKey(const Key('save-budget')));
    await tester.pumpAndSettle();
    expect(find.text('৳800 left'), findsOneWidget);
    expect(backend.budgets.single['amount'], '6000.00');
  });

  testWidgets('set a new budget', (tester) async {
    final backend = await _openFinance(tester);
    await tester.tap(find.text('Budgets'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-budget')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('budget-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transport').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('budget-amount')), '3000');
    await tester.tap(find.byKey(const Key('save-budget')));
    await tester.pumpAndSettle();
    expect(backend.budgets.single['category_id'], 'c-transport');
    expect(find.text('৳3,000 left'), findsOneWidget);
  });
}
