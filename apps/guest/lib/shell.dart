import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import 'explore/explore_screen.dart';
import 'profile/profile_screen.dart';
import 'saved/saved_screen.dart';
import 'trips/trips_screen.dart';

/// Bottom navigation: Explore, Saved, Trips, Inbox, Profile.
class GuestShell extends StatefulWidget {
  const GuestShell({super.key});

  @override
  State<GuestShell> createState() => _GuestShellState();
}

/// The tab a tapped notification's website path belongs to, or null to stay put.
int? guestTabFor(String path) {
  if (path == '/trips' || path.startsWith('/trips/') || path.startsWith('/documents/') || path.startsWith('/reviews/')) {
    return 2;
  }
  if (path == '/messages') return 3;
  if (path == '/notifications' || path.startsWith('/account')) return 4;
  if (path == '/' || path.startsWith('/stays/')) return 0;
  return null;
}

class _GuestShellState extends State<GuestShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    pushRoute.addListener(_openFromPush);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openFromPush());
  }

  @override
  void dispose() {
    pushRoute.removeListener(_openFromPush);
    super.dispose();
  }

  void _openFromPush() {
    final path = pushRoute.value;
    if (path == null || !mounted) return;
    pushRoute.value = null;
    final tab = guestTabFor(path);
    if (tab == null) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    setState(() => _tab = tab);
    context.read<Session>().refreshAccount(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final unread = session.account?.unreadMessages ?? 0;

    final pages = <Widget>[
      const ExploreScreen(),
      const SavedScreen(),
      const TripsScreen(),
      const Scaffold(body: SafeArea(child: _Inbox())),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: Column(children: [
        if (session.meta?.isTesting ?? false) const SafeArea(bottom: false, child: TestingBanner()),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: session.meta?.isTesting ?? false,
            child: IndexedStack(index: _tab, children: pages),
          ),
        ),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          if (i == 3 || i == 4) session.refreshAccount(silent: true);
        },
        destinations: [
          const NavigationDestination(icon: Icon(Icons.search_rounded), label: 'Explore'),
          const NavigationDestination(icon: Icon(Icons.favorite_border_rounded), selectedIcon: Icon(Icons.favorite_rounded), label: 'Saved'),
          const NavigationDestination(icon: Icon(Icons.luggage_outlined), selectedIcon: Icon(Icons.luggage_rounded), label: 'Trips'),
          NavigationDestination(
            icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.chat_bubble_outline_rounded)),
            selectedIcon: const Icon(Icons.chat_bubble_rounded),
            label: 'Inbox',
          ),
          const NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profile'),
        ],
      ),
    );
  }
}

class _Inbox extends StatelessWidget {
  const _Inbox();

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text('Inbox', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        ),
        const Expanded(child: ThreadsScreen(as: 'guest', showAppBar: false)),
      ]);
}
