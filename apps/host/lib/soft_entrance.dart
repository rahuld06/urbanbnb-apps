import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

extension SoftEntrance on Widget {
  /// Fades a loaded list in while it rises a little, or shows it at once when the phone has
  /// animations off. For a whole list: single cards would replay when scrolled back to.
  Widget softEntrance(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return animate(value: still ? 1 : 0, autoPlay: !still)
        .fadeIn(duration: 250.ms, curve: Curves.easeOut)
        .moveY(begin: 16, end: 0, duration: 250.ms, curve: Curves.easeOut);
  }
}
