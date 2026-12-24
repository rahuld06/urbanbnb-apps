import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:urbanbnb_guest/profile/profile_screen.dart';

void main() {
  testWidgets('the guest app shows the guest inbox, never the host one', (tester) async {
    for (final screen in const [ProfileScreen(), HelpScreen()]) {
      await tester.pumpWidget(ChangeNotifierProvider(
        create: (_) => Session(appName: 'test'),
        child: MaterialApp(home: screen),
      ));
      expect(find.text('care@urbanbnb.in'), findsOneWidget);
      expect(find.text('Copy Email'), findsOneWidget);
      expect(find.textContaining('hostsupport'), findsNothing);
    }
  });
}
