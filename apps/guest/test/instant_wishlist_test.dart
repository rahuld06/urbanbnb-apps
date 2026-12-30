import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:urbanbnb_guest/explore/explore_screen.dart';
import 'package:urbanbnb_guest/saved/saved_screen.dart';
import 'package:urbanbnb_guest/state/wishlist.dart';

/// Keeps a real saved list, but answers a heart only when the test says so.
class HeldApi extends ApiClient {
  final saved = <String>{'a'};
  final waiting = <Completer<void>>[];

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async => path.endsWith('/ids')
      ? {'ids': saved.toList()}
      : {
          'data': [
            for (final id in saved) {'id': id, 'title': 'Stay $id', 'city': 'Shillong'}
          ]
        };

  @override
  Future<dynamic> post(String path, [Map<String, dynamic>? body]) async {
    final answer = Completer<void>();
    waiting.add(answer);
    await answer.future;
    final id = path.split('/').last;
    if (!saved.remove(id)) saved.add(id);
    return {'saved': saved.contains(id)};
  }
}

void main() {
  late HeldApi api;
  late Wishlist wishlist;

  Future<void> open(WidgetTester tester, Widget screen) async {
    api = HeldApi()..token = 't';
    final session = Session(appName: 'test', api: api)..account = Account({'id': 1, 'name': 'Asha'});
    wishlist = Wishlist(session);
    await wishlist.load();
    await tester.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider.value(value: session), ChangeNotifierProvider.value(value: wishlist)],
      child: MaterialApp(home: Scaffold(body: screen)),
    ));
    await tester.pumpAndSettle();
  }

  ListingCard card(String id) => ListingCard(listing: Listing({'id': id, 'title': 'Stay $id'}));

  testWidgets('a heart fills before the server answers', (tester) async {
    await open(tester, SingleChildScrollView(child: card('b')));
    await tester.tap(find.byIcon(Icons.favorite_border_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    expect(api.saved, isNot(contains('b')));

    api.waiting.single.complete();
    await tester.pump();
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    expect(api.saved, contains('b'));
    await tester.pumpAndSettle(); // the bounce
  });

  testWidgets('a heart goes back, with a message, when the server fails', (tester) async {
    await open(tester, SingleChildScrollView(child: card('b')));
    await tester.tap(find.byIcon(Icons.favorite_border_rounded));
    await tester.pump();
    api.waiting.single.completeError(ApiException('Could not save that.'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
    expect(find.text('Could not save that.'), findsOneWidget);
  });

  testWidgets('quick taps end on the last one, on screen and on the server', (tester) async {
    for (final taps in [2, 3]) {
      await open(tester, SingleChildScrollView(child: card('b')));
      for (var i = 0; i < taps; i++) {
        await tester.tap(find.byType(IconButton));
        await tester.pump();
      }
      expect(api.waiting, hasLength(1), reason: 'one request at a time');
      for (var i = 0; i < api.waiting.length; i++) {
        api.waiting[i].complete();
        await tester.pump();
        await tester.pump();
      }
      expect(wishlist.contains('b'), taps.isOdd);
      expect(api.saved.contains('b'), taps.isOdd);
      await tester.pumpAndSettle(); // the bounce
    }
  });

  testWidgets('the Saved tab drops a place at once and brings it back if the server fails', (tester) async {
    await open(tester, const SavedScreen());
    expect(find.text('Stay a'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.favorite_rounded));
    await tester.pump();
    expect(find.text('Stay a'), findsNothing);
    expect(find.byType(Skeleton), findsNothing);

    api.waiting.single.completeError(ApiException('No connection.'));
    await tester.pumpAndSettle();
    expect(find.text('Stay a'), findsOneWidget);
    expect(find.text('No connection.'), findsOneWidget);
  });
}
