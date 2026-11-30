import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import 'firebase_options.dart';
import 'shell.dart';
import 'state/wishlist.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SocialAuth.init(() => DefaultFirebaseOptions.currentPlatform);

  final session = Session(appName: 'UrbanBnB');
  final wishlist = Wishlist(session);

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: session),
      ChangeNotifierProvider.value(value: wishlist),
    ],
    child: const GuestApp(),
  ));

  await session.start();
  wishlist.load();
}

class GuestApp extends StatelessWidget {
  const GuestApp({super.key});

  @override
  Widget build(BuildContext context) {
    final ready = context.select<Session, bool>((s) => s.ready);
    return MaterialApp(
      title: 'UrbanBnB',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: pushMessengerKey,
      navigatorKey: pushNavigatorKey,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: ready ? const GuestShell() : const _Splash(),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Image.asset('assets/logo.png', package: 'urbanbnb_core', width: 200),
        ),
      );
}
