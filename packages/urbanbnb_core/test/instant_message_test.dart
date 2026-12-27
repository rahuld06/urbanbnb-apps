import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

/// Answers a sent message only when the test says so.
class HeldApi extends ApiClient {
  late Completer<Map<String, dynamic>> sent;

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async => {
        'id': 1,
        'messages': [
          {'id': 1, 'body': 'Welcome', 'created_at': '2026-12-26T10:00:00Z'}
        ],
      };

  @override
  Future<dynamic> post(String path, [Map<String, dynamic>? body]) => (sent = Completer()).future;
}

void main() {
  late HeldApi api;

  Future<void> send(WidgetTester tester) async {
    api = HeldApi()..token = 't';
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: Session(appName: 'test', api: api)..account = Account({'id': 1}),
      child: const MaterialApp(home: ThreadScreen(threadId: 1)),
    ));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'We arrive at six');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump();
  }

  Finder inBox(String text) => find.widgetWithText(TextField, text);

  testWidgets('a message shows at once, then with its time', (tester) async {
    await send(tester);
    expect(find.text('We arrive at six'), findsOneWidget);
    expect(find.text('Sending…'), findsOneWidget);
    expect(inBox('We arrive at six'), findsNothing);

    api.sent.complete({
      'message': {'id': 2, 'body': 'We arrive at six', 'mine': true, 'created_at': '2026-12-26T11:00:00Z'},
      'warning': null,
    });
    await tester.pump();
    await tester.pump();
    expect(find.text('We arrive at six'), findsOneWidget);
    expect(find.text('Sending…'), findsNothing);
    await tester.pumpWidget(const SizedBox()); // stops the 15-second refresh
  });

  testWidgets('a message that fails goes back in the box with a reason', (tester) async {
    await send(tester);
    api.sent.completeError(ApiException('No connection.'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Sending…'), findsNothing);
    expect(inBox('We arrive at six'), findsOneWidget);
    expect(find.text('No connection.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
