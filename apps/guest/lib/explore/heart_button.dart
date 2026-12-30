import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../state/wishlist.dart';

/// Saves a stay. The heart bounces when the guest taps to save, not when saved hearts load.
class HeartButton extends StatefulWidget {
  const HeartButton(this.listingId, {super.key, this.style, this.color});
  final String listingId;
  final ButtonStyle? style;

  /// The colour while not saved.
  final Color? color;

  @override
  State<HeartButton> createState() => _HeartButtonState();
}

class _HeartButtonState extends State<HeartButton> {
  bool _bounce = false;

  @override
  Widget build(BuildContext context) {
    final saved = context.watch<Wishlist>().contains(widget.listingId);
    final heart = Icon(saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        color: saved ? const Color(0xFFE11D48) : widget.color);
    return IconButton.filledTonal(
      style: widget.style,
      onPressed: () {
        _bounce = !saved;
        context.read<Wishlist>().toggle(context, widget.listingId);
      },
      icon: saved && _bounce && !MediaQuery.disableAnimationsOf(context)
          ? heart.animate().scaleXY(begin: 0.6, end: 1, duration: 300.ms, curve: Curves.easeOutBack)
          : heart,
    );
  }
}
