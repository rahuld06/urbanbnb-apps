import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import 'bookings/bookings_screens.dart';
import 'dashboard/dashboard_screen.dart';
import 'listings/listing_screens.dart';
import 'menu/menu_screen.dart';

/// Bottom navigation: Today, Bookings, Listings, Inbox, Menu.
class HostShell extends StatefulWidget {
  const HostShell({super.key});

  @override
  State<HostShell> createState() => _HostShellState();
}

class _HostShellState extends State<HostShell> {
  int _tab = 0;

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
              Scaffold(
                appBar: AppBar(title: const Text('Inbox')),
                body: const ThreadsScreen(as: 'host', showAppBar: false),
              ),
              const MenuScreen(),
            ]),
          ),
        ),
      ]),
      bottomNavigationBar: NavigationBar(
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
    );
  }
}
