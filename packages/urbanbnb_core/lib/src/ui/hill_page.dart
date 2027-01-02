import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

/// The homestay in the hills, by day or by night to match the theme. The same picture opens the guest app.
class HillScene extends StatelessWidget {
  const HillScene({super.key, this.y = 1});

  /// Which part shows when there is not room for all of it: 1 is the ground, 0 the sky.
  final double y;

  @override
  Widget build(BuildContext context) {
    final look = Theme.of(context).brightness == Brightness.dark ? 'night' : 'day';
    return Image.asset('assets/welcome-$look.webp',
        package: 'urbanbnb_core', fit: BoxFit.cover, alignment: Alignment(0, y), excludeFromSemantics: true);
  }
}

/// The top of a main screen: a title over [HillScene], with [bottom] sitting across its lower edge.
/// Without a [bottom], the page below starts with rounded corners instead.
class HillHeader extends StatelessWidget {
  const HillHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.bottom,
    this.height = 128,
    this.y = 0.48,
    this.deep = false,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> actions;
  final Widget? bottom;

  /// Least height, without the status bar. Large text makes it taller.
  final double height;
  final double y;

  /// Dark green over the scene with white text: the host app's home.
  final bool deep;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final light = deep || theme.brightness == Brightness.dark;
    final ink = light ? Colors.white : Brand.forest;
    final top = MediaQuery.paddingOf(context).top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: light ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Stack(children: [
        Positioned.fill(bottom: bottom == null ? 0 : 28, child: HillScene(y: y)),
        if (deep)
          Positioned.fill(
            bottom: bottom == null ? 0 : 28,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xF20E3626), Color(0xB30E3626)]),
              ),
            ),
          ),
        if (bottom == null)
          Positioned(
            left: 0,
            right: 0,
            bottom: -1,
            height: 22,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              ),
            ),
          ),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: height + top, minWidth: double.infinity),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, top + 18, 16, bottom == null ? 40 : 0),
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              IconTheme.merge(
                data: IconThemeData(color: ink),
                child: Row(children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 14)],
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Semantics(
                        header: true,
                        child: Text(title,
                            style: TextStyle(
                                color: ink,
                                fontSize: leading == null ? 28 : 22,
                                height: 1.12,
                                letterSpacing: -0.8,
                                fontWeight: FontWeight.w800)),
                      ),
                      if (subtitle != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(subtitle!, style: TextStyle(color: ink)),
                        ),
                    ]),
                  ),
                  ...actions,
                ]),
              ),
              if (bottom != null) Padding(padding: const EdgeInsets.only(top: 16), child: bottom),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// A main screen with a [HillHeader] that scrolls away with the page.
class HillPage extends StatelessWidget {
  const HillPage({super.key, required this.header, required this.body, this.floatingActionButton});

  final Widget header;
  final Widget body;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: floatingActionButton,
        body: NestedScrollView(
          headerSliverBuilder: (_, __) => [SliverToBoxAdapter(child: header)],
          body: MediaQuery.removePadding(context: context, removeTop: true, child: body),
        ),
      );
}

/// Tabs in a white pill, for the [HillHeader.bottom] of a page with lists by stage.
class HillTabs extends StatelessWidget {
  const HillTabs(this.labels, {super.key, this.scrolls = false});
  final List<String> labels;
  final bool scrolls;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(16),
          boxShadow: Brand.panelShadow,
        ),
        child: TabBar(
          isScrollable: scrolls,
          tabAlignment: scrolls ? TabAlignment.start : null,
          dividerHeight: 0,
          indicatorSize: TabBarIndicatorSize.tab,
          indicator: BoxDecoration(color: context.picked, borderRadius: BorderRadius.circular(12)),
          splashBorderRadius: BorderRadius.circular(12),
          labelColor: context.onPicked,
          labelPadding: EdgeInsets.symmetric(horizontal: scrolls ? 16 : 4),
          tabs: [for (final l in labels) Tab(height: 44, child: Text(l, maxLines: 1, overflow: TextOverflow.ellipsis))],
        ),
      );
}
