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

    return HillPage(
      header: a == null
          ? HillHeader(title: 'Your UrbanBnB')
          : HillHeader(
              title: a.name,
              subtitle: a.needsEmail ? 'Add your email' : a.email,
              leading: Avatar(url: a.avatarUrl, initials: a.initials, size: 60),
              height: 150,
              y: 0.4,
              actions: [
                IconButton(
                  tooltip: 'Edit your details',
                  onPressed: () => go(EditProfileScreen()),
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
      body: ListView(padding: const EdgeInsets.only(top: 4, bottom: 16), children: [
        if (a == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Sign in to book stays, message hosts and keep your trips in one place.'),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => requireSignIn(context), child: const Text('Sign in or create an account')),
            ]),
          )
        else ...[
          const VerifyEmailBanner(),
          const SizedBox(height: 8),
          MenuGroup(title: 'Account', children: [
            MenuRow(
              Icons.notifications_none_rounded,
              'Notifications',
              badge: a.unreadNotifications,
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
            MenuRow(Icons.lock_outline_rounded, 'Change password', onTap: () => go(ChangePasswordScreen())),
            MenuRow(Icons.mail_outline_rounded, 'Email preferences', onTap: () => go(EmailPreferencesScreen())),
          ]),
        ],
        MenuGroup(title: 'Help', children: [
          MenuRow(Icons.help_outline_rounded, 'Help and support',
              tone: IconTone.pine, onTap: () => go(HelpScreen())),
        ]),
        Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 16), child: SupportEmailCard()),
        _HostBand(
          title: a?.isHost == true ? 'Switch to hosting' : 'Have a place in the hills?',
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
        if (a != null)
          MenuGroup(children: [
            MenuRow(Icons.logout_rounded, 'Sign out', tone: IconTone.pine, onTap: () async {
              await SocialAuth.signOut();
              await session.logout();
            }),
            MenuRow(Icons.no_accounts_outlined, 'Close account',
                tone: IconTone.danger, onTap: () => go(DeactivateAccountScreen())),
          ]),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Text('UrbanBnB · Homestays across Northeast India', textAlign: TextAlign.center,
              style: TextStyle(color: context.muted, fontSize: 12)),
        ),
      ]),
    );
  }
}

/// Invites guests to host, over the hill scene.
class _HostBand extends StatelessWidget {
  const _HostBand({required this.title, required this.onTap});
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Material(
          color: Brand.forest,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Stack(children: [
              Positioned(right: 0, top: 0, bottom: 0, width: 150, child: HillScene(y: 0.72)),
              const Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: 151,
                child: DecoratedBox(
                    decoration:
                        BoxDecoration(gradient: LinearGradient(colors: [Brand.forest, Color(0x000E3626)]))),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 130, 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                  const Text('Host it with the UrbanBnB Host app',
                      style: TextStyle(color: Colors.white70, fontSize: 13)),
                ]),
              ),
            ]),
          ),
        ),
      );
}
