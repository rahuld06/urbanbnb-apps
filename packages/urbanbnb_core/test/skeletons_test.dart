import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

Widget app(Widget child, {bool still = false, double textScale = 1}) => MaterialApp(
      theme: buildTheme(Brightness.light),
      builder: (context, page) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: still, textScaler: TextScaler.linear(textScale)),
        child: page!,
      ),
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('a loading screen shows its skeleton, then the content', (tester) async {
    final answer = Completer<String>();
    await tester.pumpWidget(app(AsyncView<String>(
      load: () => answer.future,
      skeleton: const SkeletonList(children: [SkeletonInfoRow()]),
      builder: (_, text, __) => Text(text),
    )));
    expect(find.byType(SkeletonInfoRow), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);

    answer.complete('Loaded');
    await tester.pumpAndSettle();
    expect(find.byType(Skeleton), findsNothing);
    expect(find.text('Loaded'), findsOneWidget);
  });

  testWidgets('the shimmer stays still when animations are turned off', (tester) async {
    const list = SkeletonList(children: [SkeletonText()]);
    await tester.pumpWidget(app(list));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(app(list, still: true));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  for (final scale in [1.0, 1.3]) {
    final shapes = <String, (Widget, Widget)>{
      'InfoRow': (const InfoRow('Check-in', '4 Nov'), const SkeletonInfoRow()),
      'StatusChip': (const StatusChip('Confirmed'), const SkeletonChip()),
      'SectionTitle': (
        const SectionTitle('Statement', padding: EdgeInsets.fromLTRB(0, 20, 0, 8)),
        const SkeletonTitle(),
      ),
      'StatTile': (const StatTile(label: 'Paid', value: '₹4,800'), const SkeletonStat()),
      'ListTile': (
        const ListTile(leading: Icon(Icons.home), title: Text('Title'), subtitle: Text('Subtitle')),
        const SkeletonTile(leading: 24),
      ),
    };
    for (final MapEntry(key: name, value: (real, skeleton)) in shapes.entries) {
      testWidgets('the skeleton is as tall as a $name at text size $scale', (tester) async {
        await tester.pumpWidget(app(
          Skeleton(
            child: SingleChildScrollView(
              child: Column(children: [
                KeyedSubtree(key: const Key('real'), child: real),
                KeyedSubtree(key: const Key('skeleton'), child: skeleton),
              ]),
            ),
          ),
          textScale: scale,
        ));
        expect(tester.getSize(find.byKey(const Key('skeleton'))).height,
            closeTo(tester.getSize(find.byKey(const Key('real'))).height, 2));
      });
    }
  }
}
