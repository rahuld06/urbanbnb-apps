import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:urbanbnb_guest/booking/checkout_screen.dart';
import 'package:urbanbnb_guest/explore/explore_screen.dart';
import 'package:urbanbnb_guest/explore/listing_screen.dart';
import 'package:urbanbnb_guest/saved/saved_screen.dart';
import 'package:urbanbnb_guest/state/wishlist.dart';
import 'package:urbanbnb_guest/trips/trip_screen.dart';
import 'package:urbanbnb_guest/trips/trips_screen.dart';

/// A server that never answers, so every screen stays on its loading view.
class SilentApi extends ApiClient {
  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) => Completer<dynamic>().future;

  @override
  Future<dynamic> post(String path, [Map<String, dynamic>? body]) => Completer<dynamic>().future;
}

final _stay = Listing({'id': 'a', 'title': 'Pine View Homestay', 'city': 'Shillong', 'nightly_price_minor': 480000});

void main() {
  final screens = <String, Widget Function()>{
    'explore': () => const ExploreScreen(),
    'listing': () => const ListingScreen(listingId: 'a'),
    'saved': () => const SavedScreen(),
    'trips': () => const TripsScreen(),
    'trip': () => const TripScreen(reference: 'BK-1'),
    'checkout': () => CheckoutScreen(
        listing: _stay, dates: DateTimeRange(start: DateTime(2027, 1, 4), end: DateTime(2027, 1, 6)), adults: 2),
    'messages': () => const ThreadsScreen(as: 'guest'),
    'conversation': () => const ThreadScreen(threadId: 1),
    'notifications': () => const NotificationsScreen(),
    'tickets': () => const TicketsScreen(),
    'ticket': () => const TicketScreen(id: 1),
    'content page': () => const ContentPageScreen(slug: 'privacy', title: 'Privacy'),
    'ID': () => const KycScreen(),
    'QR code': () => ShowQrScreen(title: 'QR', explain: '', load: () => Completer<Map<String, dynamic>>().future),
    'checklist': () => DoorChecklistScreen(title: 'Check-in', kind: 'check_in', code: '1', submit: (_, __, ___) async {}),
  };

  for (final MapEntry(key: name, value: build) in screens.entries) {
    testWidgets('$name loads with a skeleton that fits a small phone with large text', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 568)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final session = Session(appName: 'test', api: SilentApi()..token = 't')..account = Account({'id': 1, 'name': 'Asha'});

      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: session),
          ChangeNotifierProvider(create: (_) => Wishlist(session)),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (context, page) =>
              MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)), child: page!),
          home: build(),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));

      // Anything that did not fit has already failed the test.
      // The test font is far wider than ours, which can push the skeleton below the edge.
      expect(find.byType(Skeleton, skipOffstage: false), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  }
}
