import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:urbanbnb_host/bookings/bookings_screens.dart';
import 'package:urbanbnb_host/calendar/calendar_screens.dart';
import 'package:urbanbnb_host/dashboard/dashboard_screen.dart';
import 'package:urbanbnb_host/earnings/earnings_screens.dart';
import 'package:urbanbnb_host/listings/listing_screens.dart';
import 'package:urbanbnb_host/onboarding/legal_details_screen.dart';
import 'package:urbanbnb_host/onboarding/onboarding_screens.dart';
import 'package:urbanbnb_host/partner/partner_screens.dart';
import 'package:urbanbnb_host/referrals/refer_screens.dart';

/// A server that never answers, so every screen stays on its loading view.
class SilentApi extends ApiClient {
  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) => Completer<dynamic>().future;
}

void main() {
  final screens = <String, Widget Function()>{
    'dashboard': () => DashboardScreen(onOpenTab: (_) {}),
    'bookings': () => const BookingsScreen(),
    'booking': () => const HostBookingScreen(reference: 'BK-1'),
    'calendar sync': () => const CalendarSyncScreen(),
    'earnings': () => const EarningsScreen(),
    'performance': () => const AnalyticsScreen(),
    'reviews': () => const HostReviewsScreen(),
    'listings': () => const ListingsScreen(),
    'manage listing': () => const ListingManageScreen(listingId: 'a'),
    'legal details': () => const LegalDetailsScreen(),
    'onboarding': () => const OnboardingScreen(),
    'payout account': () => const PayoutAccountScreen(),
    'verification': () => const VerificationScreen(),
    'partner': () => const PartnerShell(),
    'refer a host': () => const ReferHostScreen(),
  };

  for (final MapEntry(key: name, value: build) in screens.entries) {
    testWidgets('$name loads with a skeleton that fits a small phone with large text', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 568)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final session = Session(appName: 'test', hostApp: true, api: SilentApi()..token = 't')
        ..account = Account({'id': 1, 'name': 'Asha'});

      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: session,
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (context, page) =>
              MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)), child: page!),
          home: build(),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));

      // Anything that did not fit has already failed the test.
      expect(find.byType(Skeleton), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  }
}
