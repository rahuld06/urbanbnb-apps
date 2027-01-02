import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:urbanbnb_host/bookings/bookings_screens.dart';

class FakeApi extends ApiClient {
  final sent = <String, Map<String, dynamic>?>{};
  bool refuses = false;

  @override
  Future<dynamic> post(String path, [Map<String, dynamic>? body]) async {
    sent[path] = body;
    if (refuses) throw ApiException('The server said no.');
    return {};
  }
}

/// Hosts answer a request on its card, without opening the booking.
void main() {
  late FakeApi api;
  late int reloads;

  Future<void> open(WidgetTester tester, {String status = 'requested'}) async {
    api = FakeApi();
    reloads = 0;
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: Session(appName: 'test', hostApp: true, api: api),
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: HostBookingCard(
            booking: Booking({'reference': 'BK-1', 'status': status, 'check_in': '2027-01-10', 'check_out': '2027-01-12'}),
            onChanged: () async => reloads++,
          ),
        ),
      ),
    ));
  }

  /// Opens the question. The button spins behind it, so this never settles.
  Future<void> ask(WidgetTester tester, String button) async {
    await tester.tap(find.text(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('accept asks first, then tells the server and reloads', (tester) async {
    await open(tester);
    await ask(tester, 'Accept');
    expect(api.sent, isEmpty);
    await tester.tap(find.text('Accept').last);
    await tester.pumpAndSettle();
    expect(api.sent.keys, ['/host/booking-requests/BK-1/approve']);
    expect(reloads, 1);
  });

  testWidgets('cancelling the question sends nothing', (tester) async {
    await open(tester);
    await ask(tester, 'Accept');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(api.sent, isEmpty);
    expect(reloads, 0);
  });

  testWidgets('decline passes the reason on', (tester) async {
    await open(tester);
    await ask(tester, 'Decline');
    await tester.enterText(find.byType(TextField), 'Roof repairs');
    await tester.tap(find.text('Decline').last);
    await tester.pumpAndSettle();
    expect(api.sent['/host/booking-requests/BK-1/decline'], {'reason': 'Roof repairs'});
    expect(reloads, 1);
  });

  testWidgets('a refusal is shown and nothing reloads', (tester) async {
    await open(tester);
    api.refuses = true;
    await ask(tester, 'Accept');
    await tester.tap(find.text('Accept').last);
    await tester.pumpAndSettle();
    expect(find.text('The server said no.'), findsOneWidget);
    expect(reloads, 0);
  });

  testWidgets('answered bookings have no buttons', (tester) async {
    await open(tester, status: 'confirmed');
    expect(find.text('Accept'), findsNothing);
    expect(find.text('Decline'), findsNothing);
  });
}
