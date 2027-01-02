import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import 'firebase_options.dart';
import 'shell.dart';
import 'state/wishlist.dart';
import 'welcome_screen.dart';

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

class GuestApp extends StatefulWidget {
  const GuestApp({super.key});

  @override
  State<GuestApp> createState() => _GuestAppState();
}

class _GuestAppState extends State<GuestApp> {
  bool _welcomed = false;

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
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: ready && _welcomed
            ? const GuestShell()
            : WelcomeScreen(onDone: () => setState(() => _welcomed = true)),
      ),
    );
  }
}
