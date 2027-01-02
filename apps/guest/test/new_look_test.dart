import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:urbanbnb_guest/explore/explore_screen.dart';
import 'package:urbanbnb_guest/state/wishlist.dart';
import 'package:urbanbnb_guest/trips/trips_screen.dart';

class FakeApi extends ApiClient {
  List<Map<String, dynamic>> trips = [];
  int stays = 6;
  final asked = <Map<String, dynamic>?>[];

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    if (path == '/customer/bookings') return {'data': trips};
    if (path == '/listings') {
      asked.add(query);
      return {
        'data': [for (var i = 0; i < stays; i++) {'id': '$i', 'title': 'Stay $i', 'city': 'Shillong'}]
      };
    }
    return {'ids': []};
  }
}

Map<String, dynamic> trip(int daysAhead, {String status = 'confirmed', String escrow = 'held_in_escrow'}) {
  final now = DateTime.now();
  return {
    'reference': 'BK-$daysAhead',
    'status': status,
    'check_in': ymd(DateTime(now.year, now.month, now.day + daysAhead)),
    'check_out': ymd(DateTime(now.year, now.month, now.day + daysAhead + 2)),
    'escrow': {'status': escrow},
  };
}

void main() {
  late FakeApi api;

  Future<void> open(WidgetTester tester, Widget screen, {double text = 1}) async {
    final session = Session(appName: 'test', api: api..token = 't')
      ..account = Account({'id': 1, 'name': 'Asha'})
      ..meta = Meta({
        'categories': [
          {'value': 'hill_view', 'label': 'Hill view'}
        ]
      });
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: session),
        ChangeNotifierProvider(create: (_) => Wishlist(session)),
      ],
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        builder: (context, page) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: page!),
        home: screen,
      ),
    ));
    await tester.pumpAndSettle();
  }

  setUp(() => api = FakeApi());

  for (final (days, text) in [(0, 'Today'), (1, 'Tomorrow'), (8, '8 days to go')]) {
    testWidgets('the next trip counts down: $text', (tester) async {
      api.trips = [trip(days)];
      await open(tester, const TripsScreen());
      expect(find.text(text), findsOneWidget);
      expect(find.text('Your payment is held until the stay is over'), findsOneWidget);
    });
  }

  testWidgets('no countdown or held payment before the host accepts', (tester) async {
    api.trips = [trip(8, status: 'requested', escrow: 'authorized')];
    await open(tester, const TripsScreen());
    expect(find.text('Waiting for host'), findsOneWidget);
    expect(find.textContaining('days to go'), findsNothing);
    expect(find.textContaining('payment is held'), findsNothing);
  });

  testWidgets('a type of stay filters the list, and the Map button floats only once scrolled', (tester) async {
    await open(tester, const ExploreScreen());
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Map'), findsOneWidget);

    await tester.tap(find.text('Hill view'));
    await tester.pumpAndSettle();
    expect(api.asked.last?['category'], 'hill_view');
    expect(find.text('Stays for your search'), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('home and trips fit a small phone with large text', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    api.trips = [trip(8), trip(30)];
    for (final screen in [const ExploreScreen(), const TripsScreen()]) {
      await open(tester, screen, text: 1.3); // anything that does not fit fails the test
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await tester.pumpAndSettle();
    }

    api.stays = 0;
    await open(tester, const ExploreScreen(key: Key('no stays')), text: 1.3);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('Show all stays'), findsOneWidget);
  });

  testWidgets('a small phone shows the first stay without scrolling', (tester) async {
    // Our own font: the one tests use is far wider.
    await (FontLoader(Brand.font)..addFont(rootBundle.load('packages/urbanbnb_core/fonts/Figtree.ttf'))).load();
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester, const ExploreScreen(), text: 1.3);
    expect(tester.getTopLeft(find.byType(ListingCard).first).dy, lessThan(450));
  });
}
