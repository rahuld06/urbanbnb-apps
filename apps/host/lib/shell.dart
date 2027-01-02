import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import 'bookings/bookings_screens.dart';
import 'dashboard/dashboard_screen.dart';
import 'listings/listing_screens.dart';
import 'menu/menu_screen.dart';
import 'onboarding/onboarding_screens.dart';
import 'referrals/refer_screens.dart';

/// Bottom navigation: Today, Bookings, Listings, Inbox, Menu.
class HostShell extends StatefulWidget {
  const HostShell({super.key});

  @override
  State<HostShell> createState() => _HostShellState();
}

/// The tab a tapped notification's website path belongs to, or null to stay put.
int? hostTabFor(String path) {
  if (path == '/host/requests' || path.startsWith('/host/bookings') || path == '/host/guest-reviews' || path.startsWith('/trips')) {
    return 1;
  }
  if (path.startsWith('/host/listings') || path.startsWith('/host/calendar')) return 2;
  if (path == '/messages') return 3;
  if (path == '/host/verification' || path.startsWith('/host/payout') || path == '/host/referrals' || path == '/notifications') return 4;
  if (path == '/host' || path == '/') return 0;
  return null;
}

class _HostShellState extends State<HostShell> {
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
    final tab = hostTabFor(path);
    if (tab == null) return;
    final nav = Navigator.of(context)..popUntil((r) => r.isFirst);
    setState(() => _tab = tab);
    context.read<Session>().refreshAccount(silent: true);
    // A rejected document: straight to the documents, not just the menu.
    if (path == '/host/verification') {
      nav.push(MaterialPageRoute(builder: (_) => const VerificationScreen()));
    }
    if (path == '/host/referrals') {
      nav.push(MaterialPageRoute(builder: (_) => const ReferHostScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final unread = session.account?.unreadMessages ?? 0;
    final testing = session.meta?.isTesting ?? false;

    return Scaffold(
      body: Column(children: [
        if (testing) const SafeArea(bottom: false, child: TestingBanner()),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: testing,
            child: IndexedStack(index: _tab, children: [
              DashboardScreen(onOpenTab: (i) => setState(() => _tab = i)),
              const BookingsScreen(),
              const ListingsScreen(),
              HillPage(
                header: HillHeader(title: 'Inbox'),
                body: const ThreadsScreen(as: 'host', showAppBar: false),
              ),
              const MenuScreen(),
            ]),
          ),
        ),
      ]),
      bottomNavigationBar: SoftNavBar(
        child: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          session.refreshAccount(silent: true);
        },
        destinations: [
          const NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today_rounded), label: 'Today'),
          const NavigationDestination(icon: Icon(Icons.event_note_outlined), selectedIcon: Icon(Icons.event_note_rounded), label: 'Bookings'),
          const NavigationDestination(icon: Icon(Icons.home_work_outlined), selectedIcon: Icon(Icons.home_work_rounded), label: 'Listings'),
          NavigationDestination(
            icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.chat_bubble_outline_rounded)),
            selectedIcon: const Icon(Icons.chat_bubble_rounded),
            label: 'Inbox',
          ),
          const NavigationDestination(icon: Icon(Icons.menu_rounded), label: 'Menu'),
        ],
      ),
      ),
    );
  }
}
