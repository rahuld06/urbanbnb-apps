import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import 'firebase_options.dart';
import 'onboarding/onboarding_screens.dart';
import 'shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SocialAuth.init(() => DefaultFirebaseOptions.currentPlatform);

  final session = Session(appName: 'UrbanBnB Host');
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
      home: const _Gate(),
    );
  }
}

/// Decides where a host lands: sign in → apply → onboarding (pending) → dashboard.
class _Gate extends StatelessWidget {
  const _Gate();

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    if (!session.ready) {
      return Scaffold(body: Center(child: Image.asset('assets/logo.png', package: 'urbanbnb_core', width: 200)));
    }
    if (!session.signedIn) {
      return const LoginScreen(
        title: 'UrbanBnB Host',
        subtitle: 'Sign in to manage your place, bookings and payouts.',
        allowPop: false,
      );
    }
    final host = session.account!.host;
    if (host == null) return const ApplyScreen();
    if (!host.isApproved) return const OnboardingScreen();
    return const HostShell();
  }
}
