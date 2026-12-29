import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:urbanbnb_guest/state/wishlist.dart';
import 'package:urbanbnb_guest/trips/trip_screen.dart';

class FakeApi extends ApiClient {
  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async => switch (path) {
        '/app-config' => {'payout_timing': '2 days after check-out', 'problem_report_hours': 36, 'host_response_hours': 30},
        _ => {
            'reference': 'BK-1', 'status': 'confirmed', 'check_in': '2027-01-04', 'check_out': '2027-01-06',
            'cancel_note': 'You would get ₹500.00 back under this place\'s cancellation policy.',
          },
      };
}

void main() {
  Future<Session> open(WidgetTester tester, Widget screen) async {
    tester.view
      ..physicalSize = const Size(320, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = Session(appName: 'test', api: FakeApi()..token = 't')..account = Account({'id': 1, 'name': 'Asha'});
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: session),
        ChangeNotifierProvider(create: (_) => Wishlist(session)),
      ],
      child: MaterialApp(home: screen),
    ));
    await tester.pumpAndSettle();
    return session;
  }

  testWidgets('hours come from the server, with 24 until it answers', (tester) async {
    final session = await open(tester, const DisputeScreen(reference: 'BK-1'));
    expect(find.textContaining('within 24 hours of check-in'), findsOneWidget);
    await session.loadAppConfig();
    await tester.pumpAndSettle();
    expect(find.textContaining('within 36 hours of check-in'), findsOneWidget);
    expect((session.payoutTiming, session.hostResponseHours), ('2 days after check-out', '30'));
  });

  testWidgets('cancelling shows what comes back first', (tester) async {
    await open(tester, const TripScreen(reference: 'BK-1'));
    await tester.ensureVisible(find.text('Cancel booking'));
    await tester.tap(find.text('Cancel booking'));
    await tester.pumpAndSettle();
    expect(find.textContaining('₹500.00 back'), findsOneWidget);
  });

  test('a stay carries its cancellation terms', () {
    expect(Listing({'cancellation_policy': {'key': 'strict', 'summary': 'Full refund up to 14 days.'}}).cancellationSummary, 'Full refund up to 14 days.');
    expect(Listing({}).cancellationSummary, isNull);
  });
}
