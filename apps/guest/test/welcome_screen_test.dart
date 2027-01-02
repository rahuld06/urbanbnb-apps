import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:urbanbnb_guest/main.dart';
import 'package:urbanbnb_guest/shell.dart';
import 'package:urbanbnb_guest/state/wishlist.dart';
import 'package:urbanbnb_guest/welcome_screen.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// A phone's video player that does only what the test tells it to.
class FakePlayer extends VideoPlayerPlatform {
  final events = StreamController<VideoEvent>.broadcast();
  final opened = <String?>[];
  bool broken = false;
  bool playing = false;
  bool? mixes;

  void ready() => events.add(VideoEvent(
      eventType: VideoEventType.initialized, duration: const Duration(seconds: 4), size: const Size(576, 1248)));
  void end() => events.add(VideoEvent(eventType: VideoEventType.completed));

  @override
  Future<void> init() async {}
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    opened.add(options.dataSource.asset);
    if (broken) throw Exception('no decoder');
    return 1;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => events.stream;
  @override
  Future<void> play(int playerId) async => playing = true;
  @override
  Future<void> pause(int playerId) async => playing = false;
  @override
  Future<void> dispose(int playerId) async {}
  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> seekTo(int playerId, Duration position) async {}
  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async => mixes = mixWithOthers;
  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox.expand();
}

class EmptyApi extends ApiClient {
  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async => {'data': [], 'ids': []};
}

void main() {
  late FakePlayer player;
  var done = 0;

  Future<void> open(WidgetTester tester, {bool dark = false, bool still = false, bool broken = false}) async {
    done = 0;
    VideoPlayerPlatform.instance = player = FakePlayer()..broken = broken;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(dark ? Brightness.dark : Brightness.light),
      builder: (context, page) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: still), child: page!),
      home: WelcomeScreen(onDone: () => done++),
    ));
    await tester.pump();
  }

  testWidgets('the clip plays once and the app follows when it ends', (tester) async {
    await open(tester);
    player.ready();
    await tester.pump();
    await tester.pump();
    expect(player.opened, ['assets/welcome-day.mp4']);
    expect(player.playing, isTrue);
    expect(player.mixes, isTrue, reason: 'must not stop the guest\'s music');
    expect(done, 0);

    player.end();
    await tester.pump();
    await tester.pump(const Duration(seconds: 7));
    expect(done, 1);
  });

  testWidgets('the dark theme gets the night clip', (tester) async {
    await open(tester, dark: true);
    expect(player.opened, ['assets/welcome-night.mp4']);
  });

  testWidgets('Skip and a tap anywhere go straight on, once', (tester) async {
    await open(tester);
    await tester.tap(find.text('Skip'));
    await tester.tapAt(const Offset(200, 500));
    expect(done, 1);
  });

  testWidgets('with animations off nothing plays', (tester) async {
    await open(tester, still: true);
    expect(player.opened, isEmpty);
    expect(done, 1);
  });

  testWidgets('a phone that cannot play the clip goes straight on', (tester) async {
    await open(tester, broken: true);
    await tester.pump();
    expect(done, 1);
  });

  testWidgets('a clip that never starts is given up after six seconds', (tester) async {
    await open(tester);
    await tester.pump(const Duration(seconds: 5));
    expect(done, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(done, 1);
  });

  testWidgets('the app waits for both the clip and the sign-in check', (tester) async {
    VideoPlayerPlatform.instance = player = FakePlayer();
    final session = Session(appName: 'test', api: EmptyApi());
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: session),
        ChangeNotifierProvider(create: (_) => Wishlist(session)),
      ],
      child: const GuestApp(),
    ));
    await tester.tap(find.text('Skip'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(GuestShell), findsNothing);

    session.ready = true;
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    session.notifyListeners();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(GuestShell), findsOneWidget);
    expect(find.byType(WelcomeScreen), findsNothing);
  });
}
