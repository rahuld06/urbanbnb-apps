import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:urbanbnb_host/main.dart';
import 'package:urbanbnb_host/onboarding/onboarding_screens.dart';
import 'package:urbanbnb_host/partner/partner_screens.dart';
import 'package:urbanbnb_host/referrals/refer_screens.dart';
import 'package:urbanbnb_host/referrals/saved_referral.dart';

typedef Answers = Map<String, (int, Object)>;

final sent = <String, Map>{};

Session session(Answers answers, {Map<String, dynamic>? account}) {
  sent.clear();
  final client = MockClient((r) async {
    final path = r.url.path.replaceFirst('/api/v1', '');
    if (r.body.isNotEmpty) sent[path] = jsonDecode(r.body) as Map;
    final (status, body) = answers[path] ?? (404, {'message': 'no answer for $path'});
    return http.Response.bytes(utf8.encode(jsonEncode(body)), status);
  });
  final s = Session(appName: 'test', hostApp: true, api: ApiClient(client: client)..token = 't')..ready = true;
  if (account != null) s.account = Account(account);
  return s;
}

Future<void> show(WidgetTester tester, Session s, Widget child) async {
  tester.view.physicalSize = const Size(1080, 4000);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ChangeNotifierProvider.value(value: s, child: child));
  await tester.pumpAndSettle();
}

Map<String, dynamic> dashboard(String status, String label, {String? code}) => {
      'status': status, 'status_label': label, 'code': code, 'payout_account': 'Bank ••9012',
      'share_url': code == null ? null : 'https://urbanbnb.in/host?ref=$code',
      'reward_inr': 1000, 'counts': {'pending': 1, 'rewarded': 1},
      'total_earned_inr': 1000, 'paid_inr': 0, 'balance_inr': 1000,
      'referrals': [
        {'host': 'B**** K****', 'status': 'rewarded', 'reward_inr': 1000, 'joined_at': '2026-12-01T10:00:00Z'},
        {'host': 'D**** L****', 'status': 'pending', 'reward_inr': 1000, 'joined_at': '2026-12-02T10:00:00Z'},
      ],
    };

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('only a well-formed ref is taken from a link', () {
    expect(SavedReferral.codeFrom(Uri.parse('https://urbanbnb.in/host?ref=ubnb8x4k')), 'UBNB8X4K');
    expect(SavedReferral.codeFrom(Uri.parse('/host?ref=PART9K2A')), 'PART9K2A');
    expect(SavedReferral.codeFrom(Uri.parse('/host?ref=<x>')), null);
    expect(SavedReferral.codeFrom(Uri.parse('/')), null);
  });

  testWidgets('a saved link fills in the sign-up, is checked, sent, and then forgotten', (tester) async {
    await SavedReferral.saveFrom(Uri.parse('https://urbanbnb.in/host?ref=PART9K2A'));
    final s = session({
      '/referrals/validate/PART9K2A': (200, {'valid': true, 'message': 'Referral code applied.'}),
      '/host/register': (201, {'message': 'ok'}),
    }, account: {'name': 'Asha Rai', 'role': 'customer', 'phone': '+919800000001'});
    await show(tester, s, const MaterialApp(home: ApplyScreen()));
    expect(find.text('PART9K2A'), findsOneWidget);
    expect(find.text('Referral code applied.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Asha');
    await tester.tap(find.text('Send application'));
    await tester.pumpAndSettle();
    expect(sent['/host/register']!['referral_code'], 'PART9K2A');
    expect(await SavedReferral.read(), null);
  });

  testWidgets('a code that cannot be used says why while typing', (tester) async {
    final s = session({
      '/referrals/validate/PARTAAAA': (422, {'valid': false, 'message': 'This partner code is not active yet'}),
    }, account: {'name': 'Asha', 'role': 'customer', 'phone': '+919800000001'});
    await show(tester, s, const MaterialApp(home: ApplyScreen()));
    await tester.enterText(find.widgetWithText(TextField, 'Referral code (optional)'), 'PARTAAAA');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.text('This partner code is not active yet'), findsOneWidget);
  });

  testWidgets('a partner gets only the two partner tabs, and no code while pending', (tester) async {
    final s = session({'/partner/dashboard': (200, dashboard('pending', 'Pending Approval'))},
        account: {'name': 'Asha', 'role': 'partner'});
    await show(tester, s, const HostApp());
    expect(find.byType(PartnerShell), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(2));
    expect(find.text('Pending Approval'), findsOneWidget);
    expect(find.text('Your referral code'), findsNothing);
    for (final hidden in ['Today', 'Listings', 'Bookings']) {
      expect(find.text(hidden), findsNothing);
    }
  });

  testWidgets('an approved partner sees the code, masked hosts and payouts', (tester) async {
    final s = session({'/partner/dashboard': (200, dashboard('approved', 'Approved', code: 'PART9K2A'))},
        account: {'name': 'Asha', 'role': 'partner'});
    await show(tester, s, const HostApp());
    expect(find.text('PART9K2A'), findsOneWidget);
    expect(find.text('https://urbanbnb.in/host?ref=PART9K2A'), findsOneWidget);
    expect(find.text('D**** L****'), findsOneWidget);
    await tester.tap(find.text('Earnings / Payouts').last);
    await tester.pumpAndSettle();
    expect(find.text('Waiting to be paid'), findsOneWidget);
    expect(find.text('We pay to: Bank ••9012'), findsOneWidget);
  });

  testWidgets('a host can open Refer a Host, with the host inbox to copy', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') copied = (c.arguments as Map)['text'] as String;
      return null;
    });
    final s = session({
      '/host/referrals': (200, dashboard('', '', code: 'UBNB8X4K')),
      '/app-config': (200, {'host_support_email': 'desk@example.com', 'guest_support_email': 'g@example.com'}),
    });
    await show(tester, s, const MaterialApp(home: ReferHostScreen()));
    expect(find.text('UBNB8X4K'), findsOneWidget);
    expect(find.text('hostsupport@urbanbnb.in'), findsOneWidget); // before the server answers
    await s.loadAppConfig();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy Email'));
    await tester.pump();
    expect(copied, 'desk@example.com');
    expect(find.text('Email address copied.'), findsOneWidget);
  });
}
