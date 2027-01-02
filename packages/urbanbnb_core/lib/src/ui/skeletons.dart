import 'package:flutter/material.dart';

/// Placeholder shapes shown while a screen loads. Each screen lays them out like its real content,
/// so nothing jumps when the content arrives. Every shape must sit inside a [Skeleton].
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, required this.child});
  final Widget child;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _shimmer = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Plain grey shapes for people who have animations turned off.
    if (MediaQuery.disableAnimationsOf(context)) {
      _shimmer.value = 0;
    } else if (!_shimmer.isAnimating) {
      _shimmer.repeat();
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Loading',
        container: true,
        child: ExcludeSemantics(
          child: IgnorePointer(child: _Shimmer(animation: _shimmer, child: widget.child)),
        ),
      );
}

class _Shimmer extends InheritedWidget {
  const _Shimmer({required this.animation, required super.child});
  final Animation<double> animation;

  @override
  bool updateShouldNotify(_Shimmer old) => animation != old.animation;
}

/// A whole loading screen: a list that does not scroll and is cut off at the bottom edge.
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.padding = const EdgeInsets.all(16),
    this.separator = const SizedBox.shrink(),
    required this.children,
  });
  final EdgeInsets padding;
  final Widget separator;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Skeleton(
        child: ListView.separated(
          physics: const NeverScrollableScrollPhysics(),
          padding: padding,
          itemCount: children.length,
          separatorBuilder: (_, __) => separator,
          itemBuilder: (_, i) => children[i],
        ),
      );
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, this.height, this.radius = 12});

  /// The size of the app's full-width buttons.
  const SkeletonBox.button({super.key})
      : width = null,
        height = 50,
        radius = 12;

  /// The size of a one-line text field.
  const SkeletonBox.field({super.key})
      : width = null,
        height = 52,
        radius = 12;

  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // The website's photo shimmer uses the same two greys.
    final base = dark ? const Color(0xFF222B26) : const Color(0xFFECECEC);
    final shine = dark ? const Color(0xFF2D3832) : const Color(0xFFF6F6F6);
    final shimmer = context.dependOnInheritedWidgetOfExactType<_Shimmer>()!.animation;
    return SizedBox(
      width: width,
      height: height,
      child: AnimatedBuilder(
        animation: shimmer,
        builder: (_, __) => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: LinearGradient(
              begin: Alignment(-3 + 4 * shimmer.value, 0),
              end: Alignment(-1 + 4 * shimmer.value, 0),
              colors: [base, shine, base],
            ),
          ),
        ),
      ),
    );
  }
}

/// Stands in for text and takes the same height as [lines] lines of it.
class SkeletonText extends StatelessWidget {
  const SkeletonText({super.key, this.width = double.infinity, this.size, this.lineHeight, this.lines = 1});
  final double width;

  /// Font size and line height; the surrounding text style's when not given.
  final double? size;
  final double? lineHeight;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final font = MediaQuery.textScalerOf(context).scale(size ?? DefaultTextStyle.of(context).style.fontSize ?? 14);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < lines; i++)
        Stack(alignment: Alignment.centerLeft, children: [
          // An empty line of text gives the row its exact height and baseline.
          Text(' ', style: TextStyle(fontSize: size, height: lineHeight)),
          FractionallySizedBox(
            // The last line of a paragraph is shorter.
            widthFactor: lines > 1 && i == lines - 1 ? 0.6 : null,
            child: SkeletonBox(width: width, height: font * 0.75, radius: 5),
          ),
        ]),
    ]);
  }
}

/// Like StatusChip.
class SkeletonChip extends StatelessWidget {
  const SkeletonChip({super.key});

  @override
  Widget build(BuildContext context) =>
      SkeletonBox(width: 82, height: MediaQuery.textScalerOf(context).scale(12) * 1.43 + 8, radius: 999);
}

/// Like SectionTitle.
class SkeletonTitle extends StatelessWidget {
  const SkeletonTitle({super.key, this.padding = const EdgeInsets.fromLTRB(0, 20, 0, 8)});
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: padding, child: const SkeletonText(width: 170, size: 19, lineHeight: 1.5));
}

/// Like InfoRow.
class SkeletonInfoRow extends StatelessWidget {
  const SkeletonInfoRow({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Expanded(child: SkeletonText(width: 110)),
          SizedBox(width: 12),
          Expanded(child: SkeletonText(width: 90)),
        ]),
      );
}

/// Like StatTile.
class SkeletonStat extends StatelessWidget {
  const SkeletonStat({super.key});

  @override
  Widget build(BuildContext context) => const Card(
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SkeletonText(width: 96, size: 13),
            SizedBox(height: 6),
            SkeletonText(width: 80, size: 22, lineHeight: 1.27),
          ]),
        ),
      );
}

/// The two-column grid of StatTiles.
class SkeletonStatGrid extends StatelessWidget {
  const SkeletonStatGrid({super.key, this.count = 4, this.padding = EdgeInsets.zero});
  final int count;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
        // The tiles' height comes from the grid, not from the text size.
        child: GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          padding: padding,
          children: List.filled(count, const SkeletonStat()),
        ),
      );
}

/// Like a ListTile. Give [leading] the width of the icon or photo, and [subtitles] the number of lines under the title.
class SkeletonTile extends StatelessWidget {
  const SkeletonTile({
    super.key,
    this.leading,
    this.leadingRadius = 6,
    this.subtitles = 1,
    this.trailing,
    this.contentPadding,
  });
  final double? leading;
  final double leadingRadius;
  final int subtitles;
  final Widget? trailing;
  final EdgeInsets? contentPadding;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: contentPadding,
        isThreeLine: subtitles > 2,
        leading: leading == null ? null : SkeletonBox(width: leading, height: leading, radius: leadingRadius),
        title: const SkeletonText(width: 170),
        subtitle: subtitles == 0 ? null : SkeletonText(width: 220, lines: subtitles),
        trailing: trailing,
      );
}

/// A card with a photo on the left, then a status chip and [lines] lines of text.
class SkeletonPhotoCard extends StatelessWidget {
  const SkeletonPhotoCard({super.key, required this.photoHeight, required this.lines});
  final double photoHeight;
  final int lines;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: Row(children: [
          SkeletonBox(width: 110, height: photoHeight, radius: 0),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SkeletonChip(),
                const SizedBox(height: 6),
                SkeletonText(width: 170, lines: lines),
              ]),
            ),
          ),
        ]),
      );
}

/// The same shape [count] times, one under the other.
class SkeletonRepeat extends StatelessWidget {
  const SkeletonRepeat(this.count, this.child, {super.key});
  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: List.filled(count, child));
}
