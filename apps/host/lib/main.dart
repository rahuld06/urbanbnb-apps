import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import 'firebase_options.dart';
import 'onboarding/onboarding_screens.dart';
import 'partner/partner_screens.dart';
import 'referrals/saved_referral.dart';
import 'shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SocialAuth.init(() => DefaultFirebaseOptions.currentPlatform);

  // Opened from https://urbanbnb.in/host?ref=CODE, now or later while running.
  final binding = WidgetsBinding.instance..addObserver(ReferralLinkObserver());
  final link = Uri.tryParse(binding.platformDispatcher.defaultRouteName);
  if (link != null) await SavedReferral.saveFrom(link);

  final session = Session(appName: 'UrbanBnB Host', hostApp: true);
  runApp(ChangeNotifierProvider.value(value: session, child: const HostApp()));
  await session.start();
}

class HostApp extends StatelessWidget {
  const HostApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'UrbanBnB Host',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: pushMessengerKey,
      navigatorKey: pushNavigatorKey,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      // A referral link is not a screen: whatever address opened the app, start at the gate.
      onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => const _Gate()),
      onGenerateInitialRoutes: (_) => [MaterialPageRoute(builder: (_) => const _Gate())],
    );
  }
}

/// Decides where a host lands: sign in → partner tabs, or apply → onboarding (pending) → dashboard.
class _Gate extends StatelessWidget {
  const _Gate();

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    if (!session.ready) {
      return Scaffold(
        body: Stack(fit: StackFit.expand, children: [
          HillScene(),
          Align(
              alignment: const Alignment(0, -0.6),
              child: Image.asset('assets/logo.png', package: 'urbanbnb_core', width: 200)),
        ]),
      );
    }
    if (!session.signedIn) {
      return LoginScreen(
        title: 'UrbanBnB Host',
        subtitle: 'Sign in to manage your place, bookings and payouts.',
        allowPop: false,
        footer: TextButton(
          onPressed: () =>
              Navigator.push(context, MaterialPageRoute(builder: (_) => const PartnerSignUpScreen())),
          child: const Text('Work with us as a freelancer partner'),
        ),
      );
    }
    if (session.account!.isPartner) return const PartnerShell();
    final host = session.account!.host;
    if (host == null) return const ApplyScreen();
    if (!host.isApproved) return const OnboardingScreen();
    return const HostShell();
  }
}
