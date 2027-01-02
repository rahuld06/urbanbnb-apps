import 'dart:async';

import 'package:flutter/material.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:video_player/video_player.dart';

/// Shown while the app starts: a family arriving at a homestay, by day or by night to match the
/// theme. Calls [onDone] when the clip ends, on a tap, or at once if it must not or cannot play.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  VideoPlayerController? _film;
  Timer? _limit;
  late String _look;
  bool _started = false;
  bool _done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _look = Theme.of(context).brightness == Brightness.dark ? 'night' : 'day';
    if (MediaQuery.disableAnimationsOf(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
      return;
    }
    // A phone that never gets the clip going must still reach the app.
    _limit = Timer(const Duration(seconds: 6), _finish);
    _play();
  }

  Future<void> _play() async {
    // mixWithOthers: the clip is silent, so it must not stop the guest's music.
    final film = _film = VideoPlayerController.asset('assets/welcome-$_look.mp4',
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
    film.addListener(() {
      if (film.value.isCompleted || film.value.hasError) _finish();
    });
    try {
      await film.initialize();
      if (!mounted) return;
      setState(() {});
      await film.play();
    } catch (_) {
      _finish();
    }
  }

  void _finish() {
    if (_done || !mounted) return;
    _done = true;
    _limit?.cancel();
    widget.onDone();
  }

  @override
  void dispose() {
    _limit?.cancel();
    _film?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final film = _film;
    final ink = _look == 'night' ? Colors.white : Brand.forest;
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _finish,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset('assets/welcome-$_look.webp',
                fit: BoxFit.cover, alignment: Alignment.bottomCenter, excludeFromSemantics: true),
            if (film != null && film.value.isInitialized)
              FittedBox(
                fit: BoxFit.cover,
                alignment: Alignment.bottomCenter,
                clipBehavior: Clip.hardEdge,
                child: SizedBox.fromSize(size: film.value.size, child: VideoPlayer(film)),
              ),
            SafeArea(
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _finish,
                      style: TextButton.styleFrom(foregroundColor: ink),
                      child: const Text('Skip'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Image.asset('assets/logo.png', package: 'urbanbnb_core', width: 180),
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text('Stay somewhere\nworth coming back to.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: ink, fontSize: 26, height: 1.15, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
