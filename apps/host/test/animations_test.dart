import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:urbanbnb_host/bookings/bookings_screens.dart';
import 'package:urbanbnb_host/dashboard/dashboard_screen.dart';
import 'package:urbanbnb_host/earnings/earnings_screens.dart';

class RequestApi extends ApiClient {
  String status = 'requested';
  bool refuses = false;

  Map<String, dynamic> get _booking => {
        'reference': 'BK-1',
        'status': status,
        'check_in': '2027-01-10',
        'check_out': '2027-01-12',
        'nights': 2,
        'guests': 2,
        'listing': {'id': 'a', 'title': 'Pine View'},
        'guest': {'name': 'Asha'},
      };

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async => switch (path) {
        '/host/bookings' => {'data': [_booking]},
        '/host/dashboard' => {'in_escrow_minor': 480000, 'can_receive_payouts': true},
        '/host/earnings/summary' => {'funds_in_escrow_minor': 480000, 'upcoming_stays': 1},
        '/host/earnings/ledger' => {'data': []},
        '/host/analytics' => {
            'months': [
              {'label': 'Dec', 'revenue_minor': 480000}
            ],
            'by_listing': [],
          },
        _ => {'data': _booking},
      };

  @override
  Future<dynamic> post(String path, [Map<String, dynamic>? body]) async {
    if (refuses) throw ApiException('The server said no.');
    status = 'confirmed';
    return {};
  }
}

void main() {
  late RequestApi api;
  final tick = find.byIcon(Icons.check_circle_rounded);

  Future<void> open(WidgetTester tester, Widget screen, {bool still = false}) async {
    api = RequestApi()..token = 't';
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: Session(appName: 'test', hostApp: true, api: api)..account = Account({'id': 1}),
      child: MaterialApp(
        home: Builder(
          builder: (context) =>
              MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: still), child: screen),
        ),
      ),
    ));
  }

  double opacity(WidgetTester tester, String text) => tester
      .widgetList<FadeTransition>(find.ancestor(of: find.text(text).first, matching: find.byType(FadeTransition)))
      .map((f) => f.opacity.value)
      .reduce((a, b) => a * b);

  Future<void> accept(WidgetTester tester) async {
    await tester.tap(find.text('Accept booking'));
    // The button spins behind the question, so this never settles.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
  }

  final screens = <String, (Widget, String)>{
    'bookings': (const BookingsScreen(), 'Asha'),
    'home': (DashboardScreen(onOpenTab: (_) {}), 'Held in escrow'),
    'earnings': (const EarningsScreen(), 'Held in escrow'),
    'performance': (const AnalyticsScreen(), 'Your earnings'),
  };
  for (final MapEntry(key: name, value: (screen, text)) in screens.entries) {
    testWidgets('$name fades in and ends fully visible', (tester) async {
      await open(tester, screen);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 60));
      expect(opacity(tester, text), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(opacity(tester, text), 1);
    });

    testWidgets('$name shows at once when animations are off', (tester) async {
      await open(tester, screen, still: true);
      await tester.pump();
      await tester.pump();
      expect(opacity(tester, text), 1);
      await tester.pumpAndSettle();
    });
  }

  for (final still in [false, true]) {
    testWidgets('accepting a request shows a tick (animations off: $still)', (tester) async {
      await open(tester, const HostBookingScreen(reference: 'BK-1'), still: still);
      await tester.pumpAndSettle();
      expect(tick, findsNothing);
      await accept(tester);
      expect(tick, findsOneWidget);
      expect(find.text('Accept booking'), findsNothing);
    });
  }

  testWidgets('no tick when the server refuses', (tester) async {
    await open(tester, const HostBookingScreen(reference: 'BK-1'));
    await tester.pumpAndSettle();
    api.refuses = true;
    await accept(tester);
    expect(tick, findsNothing);
    expect(find.text('The server said no.'), findsOneWidget);
  });
}
