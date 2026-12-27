import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:urbanbnb_host/calendar/calendar_screens.dart';
import 'package:urbanbnb_host/listings/listing_screens.dart';

/// Answers changes only when the test says so.
class HeldApi extends ApiClient {
  Completer<Map<String, dynamic>>? change;
  final nights = <Map<String, dynamic>>[];

  Future<dynamic> _hold() => (change = Completer()).future;

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    if (path == '/host/calendar-feeds') {
      return {
        'data': [
          {
            'listing_id': 'a',
            'title': 'Pine View',
            'feeds': [
              {'id': 1, 'name': 'Airbnb', 'last_synced_at': '2026-12-26T10:00:00Z', 'sync_interval_minutes': 60}
            ],
          }
        ]
      };
    }
    if (path.endsWith('/calendar')) return {'nights': nights};
    return {
      'id': 'a',
      'title': 'Pine View',
      'status': 'draft',
      'photos': [
        {'id': 1, 'url': ''},
        {'id': 2, 'url': ''},
      ],
    };
  }

  @override
  Future<dynamic> post(String path, [Map<String, dynamic>? body]) => _hold();
  @override
  Future<dynamic> patch(String path, [Map<String, dynamic>? body]) => _hold();
  @override
  Future<dynamic> delete(String path, [Map<String, dynamic>? body]) => _hold();
}

void main() {
  late HeldApi api;

  Future<void> open(WidgetTester tester, Widget screen) async {
    tester.view
      ..physicalSize = const Size(400, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    api = HeldApi()..token = 't';
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: Session(appName: 'test', hostApp: true, api: api)..account = Account({'id': 1}),
      child: MaterialApp(home: screen),
    ));
    await tester.pumpAndSettle();
  }

  final failure = ApiException('The server said no.');

  testWidgets('a blocked night shows at once and opens again if the server fails', (tester) async {
    await open(tester, const ListingCalendarScreen(listingId: 'a', title: 'Pine View'));
    await tester.tap(find.byIcon(Icons.chevron_right)); // next month: no past days
    await tester.pumpAndSettle();

    Color? night() => (tester
            .widget<Container>(find.ancestor(of: find.text('15'), matching: find.byType(Container)).first)
            .decoration as BoxDecoration?)
        ?.color;
    expect(night(), isNull);

    Future<void> block() async {
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose action'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Block this night'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear')); // the selection circle hides the night's colour
      await tester.pumpAndSettle();
    }

    await block();
    expect(night(), isNotNull);
    api.change!.completeError(failure);
    await tester.pumpAndSettle();
    expect(night(), isNull);
    expect(find.text('The server said no.'), findsOneWidget);
  });

  testWidgets('a removed photo goes at once and comes back if the server fails', (tester) async {
    await open(tester, const ListingManageScreen(listingId: 'a'));
    Future<void> remove() async {
      await tester.tap(find.byIcon(Icons.close).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
    }

    await remove();
    expect(find.text('Photos (1)'), findsOneWidget);
    api.change!.completeError(failure);
    await tester.pumpAndSettle();
    expect(find.text('Photos (2)'), findsOneWidget);
    expect(find.text('The server said no.'), findsOneWidget);

    await remove();
    api.change!.complete({});
    await tester.pumpAndSettle();
    expect(find.text('Photos (1)'), findsOneWidget);
  });

  testWidgets('how often a calendar syncs changes at once and goes back if the server fails', (tester) async {
    await open(tester, const CalendarSyncScreen());
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Every 6 hours'));
    await tester.pumpAndSettle();
    expect(find.textContaining('every 360 min'), findsOneWidget);

    api.change!.completeError(failure);
    await tester.pumpAndSettle();
    expect(find.textContaining('every 60 min'), findsOneWidget);
    expect(find.text('The server said no.'), findsOneWidget);
  });
}
