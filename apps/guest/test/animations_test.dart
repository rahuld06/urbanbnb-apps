import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:urbanbnb_guest/booking/checkout_screen.dart';
import 'package:urbanbnb_guest/explore/explore_screen.dart';
import 'package:urbanbnb_guest/explore/heart_button.dart';
import 'package:urbanbnb_guest/saved/saved_screen.dart';
import 'package:urbanbnb_guest/state/wishlist.dart';
import 'package:urbanbnb_guest/trips/trip_screen.dart';

const _booking = {
  'reference': 'BK-1',
  'status': 'requested',
  'payment_status': 'authorised',
  'check_in': '2027-01-10',
  'check_out': '2027-01-12',
  'nights': 2,
  'guests': 2,
  'total_minor': 480000,
};

class GuestApi extends ApiClient {
  final saved = <String>{};
  bool verifies = true;

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async => switch (path) {
        '/customer/wishlist/ids' => {'ids': saved.toList()},
        _ when path.startsWith('/customer/bookings') => {'data': _booking},
        _ => {
            'data': [
              {'id': 'a', 'title': 'Pine View', 'city': 'Shillong'}
            ]
          },
      };

  @override
  Future<dynamic> post(String path, [Map<String, dynamic>? body]) async {
    if (path.startsWith('/customer/wishlist/')) return {'saved': true};
    if (path.endsWith('/verify') && !verifies) throw ApiException('Not yet.');
    return {
      'booking': _booking,
      'payment': {'key_id': 'k', 'order_id': 'o', 'amount': 480000},
    };
  }
}

void main() {
  late GuestApi api;
  late Wishlist wishlist;

  Future<void> open(WidgetTester tester, Widget screen, {bool still = false}) async {
    api = GuestApi()..token = 't';
    final session = Session(appName: 'test', api: api)..account = Account({'id': 1, 'name': 'Asha'});
    wishlist = Wishlist(session);
    await tester.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider.value(value: session), ChangeNotifierProvider.value(value: wishlist)],
      child: MaterialApp(
        builder: (context, page) =>
            MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: still), child: page!),
        home: screen,
      ),
    ));
  }

  /// Multiplies every fade around the text, whichever widget draws it.
  double opacity(WidgetTester tester, String text) {
    var v = 1.0;
    for (final e in find.ancestor(of: find.text(text), matching: find.byWidgetPredicate((w) => w is FadeTransition || w is SliverOpacity)).evaluate()) {
      final w = e.widget;
      v *= w is FadeTransition ? w.opacity.value : (w as SliverOpacity).opacity;
    }
    return v;
  }

  for (final (name, screen) in [('explore', const ExploreScreen()), ('saved', const SavedScreen())]) {
    testWidgets('$name: stays fade in and end fully visible', (tester) async {
      await open(tester, screen);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 60));
      expect(opacity(tester, 'Pine View'), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(opacity(tester, 'Pine View'), 1);
    });

    testWidgets('$name: stays show at once when animations are off', (tester) async {
      await open(tester, screen, still: true);
      await tester.pump();
      await tester.pump();
      expect(opacity(tester, 'Pine View'), 1);
      await tester.pumpAndSettle();
    });
  }

  final bounce = find.descendant(of: find.byType(HeartButton), matching: find.byType(Animate));

  testWidgets('a heart bounces on a tap to save', (tester) async {
    await open(tester, const Scaffold(body: HeartButton('a')));
    await tester.tap(find.byType(HeartButton));
    await tester.pump();
    await tester.pump();
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    expect(bounce, findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('a heart does not bounce with animations off', (tester) async {
    await open(tester, const Scaffold(body: HeartButton('a')), still: true);
    await tester.tap(find.byType(HeartButton));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    expect(bounce, findsNothing);
  });

  testWidgets('hearts saved earlier fill in without bouncing', (tester) async {
    await open(tester, const Scaffold(body: HeartButton('a')));
    api.saved.add('a');
    await wishlist.load();
    await tester.pump();
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    expect(bounce, findsNothing);
  });

  Future<void> pay(WidgetTester tester, {bool verifies = true}) async {
    tester.view
      ..physicalSize = const Size(400, 1200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('razorpay_flutter'),
        (call) async => call.method != 'open'
            ? null
            : {
                'type': 0,
                'data': {'razorpay_payment_id': 'pay_1', 'razorpay_order_id': 'o', 'razorpay_signature': 's'}
              });
    final dates = DateTimeRange(start: DateTime(2027, 1, 10), end: DateTime(2027, 1, 12));
    await open(
        tester,
        CheckoutScreen(
            listing: Listing({'id': 'a', 'title': 'Pine View'}), dates: dates, adults: 2, unpaid: Booking(_booking)));
    api.verifies = verifies;
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Pay ₹'));
    await tester.pumpAndSettle();
  }

  final tick = find.byIcon(Icons.check_circle_rounded);

  testWidgets('a verified payment shows the tick', (tester) async {
    await pay(tester);
    expect(find.text('Payment successful'), findsOneWidget);
    expect(tick, findsOneWidget);
  });

  testWidgets('a payment still being confirmed shows no tick', (tester) async {
    await pay(tester, verifies: false);
    expect(find.text('Confirming your payment'), findsOneWidget);
    expect(tick, findsNothing);
  });

  for (final (button, page) in [('View booking', TripScreen), ('Close', BookingDoneScreen)]) {
    testWidgets('after paying, "$button" opens $page', (tester) async {
      await pay(tester);
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(find.byType(page), findsOneWidget);
      expect(find.byType(CheckoutScreen), findsNothing);
    });
  }
}
