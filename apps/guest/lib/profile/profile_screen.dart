import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import '../trips/trip_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final a = session.account;

    void go(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(children: [
        if (a == null)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Your UrbanBnB', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const Text('Sign in to book stays, message hosts and keep your trips in one place.',
                  style: TextStyle(color: Brand.muted)),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => requireSignIn(context), child: const Text('Sign in or create an account')),
            ]),
          )
        else ...[
          const VerifyEmailBanner(),
          ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            leading: Avatar(url: a.avatarUrl, initials: a.initials, size: 56),
            title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            subtitle: Text(a.needsEmail ? 'Add your email' : a.email),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => go(const EditProfileScreen()),
          ),
          const Divider(),
          ListTile(
            leading: Badge(
              isLabelVisible: a.unreadNotifications > 0,
              label: Text('${a.unreadNotifications}'),
              child: const Icon(Icons.notifications_none_rounded),
            ),
            title: const Text('Notifications'),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => NotificationsScreen(
                    onOpenBooking: (c, ref) =>
                        Navigator.push(c, MaterialPageRoute(builder: (_) => TripScreen(reference: ref))),
                  ),
                ),
              );
              session.refreshAccount(silent: true);
            },
          ),
          ListTile(
            leading: const Icon(Icons.lock_outline_rounded),
            title: const Text('Change password'),
            onTap: () => go(const ChangePasswordScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.mail_outline_rounded),
            title: const Text('Email preferences'),
            onTap: () => go(const EmailPreferencesScreen()),
          ),
        ],
        const Divider(),
        ListTile(
          leading: const Icon(Icons.help_outline_rounded),
          title: const Text('Help and support'),
          onTap: () => go(const HelpScreen()),
        ),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: SupportEmailCard()),
        ListTile(
          leading: const Icon(Icons.home_work_outlined),
          title: Text(a?.isHost == true ? 'Switch to hosting' : 'Become a host'),
          subtitle: const Text('Manage your place in the UrbanBnB Host app'),
          onTap: () => showModalBottomSheet(
            context: context,
            builder: (c) => SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Host on UrbanBnB', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  const Text(
                    'Hosting happens in the separate UrbanBnB Host app: apply, upload your ID, add your payout account, '
                    'list your place and accept bookings. Sign in there with this same account.',
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => openUrl(context, '${AppConfig.webBase}/become-a-host', external: true),
                    child: const Text('Or apply on the website'),
                  ),
                ]),
              ),
            ),
          ),
        ),
        if (a != null) ...[
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout_rounded),
            title: const Text('Sign out'),
            onTap: () async {
              await SocialAuth.signOut();
              await session.logout();
            },
          ),
          ListTile(
            leading: const Icon(Icons.no_accounts_outlined, color: Brand.danger),
            title: const Text('Close account', style: TextStyle(color: Brand.danger)),
            onTap: () => go(const DeactivateAccountScreen()),
          ),
        ],
        const Padding(
          padding: EdgeInsets.all(24),
          child: Text('UrbanBnB · Homestays across Northeast India', textAlign: TextAlign.center,
              style: TextStyle(color: Brand.muted, fontSize: 12)),
        ),
      ]),
    );
  }
}
