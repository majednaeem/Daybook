import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:nbot_ai/app.dart';
import 'package:nbot_ai/core/api_client.dart';

ApiClient _clientReturning(int status, String body) => ApiClient(
      baseUrl: 'http://test',
      httpClient: MockClient((_) async => http.Response(body, status)),
    );

void main() {
  testWidgets('shows five tabs and switches between them', (tester) async {
    await tester.pumpWidget(NbotApp(apiClient: _clientReturning(200, '{"status":"ok"}')));
    await tester.pumpAndSettle();

    for (final label in ['Home', 'Tasks', 'Finance', 'Insights', 'AI Assistant']) {
      expect(find.widgetWithText(NavigationDestination, label), findsOneWidget);
    }

    await tester.tap(find.widgetWithText(NavigationDestination, 'Finance'));
    await tester.pumpAndSettle();
    expect(find.textContaining('step 4'), findsOneWidget);
  });

  testWidgets('home shows server connected when health check passes', (tester) async {
    await tester.pumpWidget(NbotApp(apiClient: _clientReturning(200, '{"status":"ok"}')));
    await tester.pumpAndSettle();
    expect(find.text('Server connected'), findsOneWidget);
  });

  testWidgets('home shows retry when server is down', (tester) async {
    await tester.pumpWidget(NbotApp(apiClient: _clientReturning(500, 'error')));
    await tester.pumpAndSettle();
    expect(find.text('Server not reachable'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('language toggle switches to Bengali', (tester) async {
    await tester.pumpWidget(NbotApp(apiClient: _clientReturning(200, '{"status":"ok"}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('language-toggle')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(NavigationDestination, 'কাজ'), findsOneWidget);
  });
}
