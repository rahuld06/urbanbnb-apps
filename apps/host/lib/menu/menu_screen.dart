import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import '../calendar/calendar_screens.dart';
import '../earnings/earnings_screens.dart';
import '../onboarding/onboarding_screens.dart';
import '../referrals/refer_screens.dart';

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final a = session.account;
    void go(Widget w) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => w));

    return Scaffold(
      appBar: AppBar(title: const Text('Menu')),
      body: ListView(children: [
        const VerifyEmailBanner(),
        if (a != null)
          ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            leading: Avatar(url: a.avatarUrl, initials: a.initials, size: 56),
            title: Text(a.host?.displayName ?? a.name,
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            subtitle: Text(a.needsEmail ? 'Add your email' : a.email),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => go(const EditProfileScreen()),
          ),
        const Divider(),
        const _Header('Money'),
        ListTile(
            leading: const Icon(Icons.payments_outlined),
            title: const Text('Earnings and payouts'),
            onTap: () => go(const EarningsScreen())),
        ListTile(
          leading: const Icon(Icons.account_balance_outlined),
          title: const Text('Payout account'),
          subtitle: a?.host?.canReceivePayouts == true
              ? const Text('Verified')
              : const Text('Add or verify your bank account'),
          onTap: () => go(const PayoutAccountScreen()),
        ),
        ListTile(
            leading: const Icon(Icons.insights_outlined),
            title: const Text('Performance'),
            onTap: () => go(const AnalyticsScreen())),
        ListTile(
            leading: const Icon(Icons.card_giftcard_rounded),
            title: const Text('Refer a Host'),
            subtitle: const Text('Share your code and earn'),
            onTap: () => go(const ReferHostScreen())),
        const _Header('Hosting'),
        ListTile(
            leading: const Icon(Icons.sync_rounded),
            title: const Text('Calendar sync'),
            subtitle: const Text('Airbnb, Booking.com and others'),
            onTap: () => go(const CalendarSyncScreen())),
        ListTile(
            leading: const Icon(Icons.reviews_outlined),
            title: const Text('Reviews'),
            onTap: () => go(const HostReviewsScreen())),
        ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: const Text('Verification documents'),
            onTap: () => go(const VerificationScreen())),
        const _Header('Account'),
        ListTile(
          leading: const Icon(Icons.notifications_none_rounded),
          title: const Text('Notifications'),
          onTap: () => go(const NotificationsScreen()),
        ),
        ListTile(
          leading: const Icon(Icons.lock_outline_rounded),
          title: Text(
              a?.hasPassword == true ? 'Change password' : 'Set a password'),
          onTap: () => go(a?.hasPassword == true
              ? const ChangePasswordScreen()
              : const SetPasswordScreen()),
        ),
        ListTile(
            leading: const Icon(Icons.mail_outline_rounded),
            title: const Text('Email preferences'),
            onTap: () => go(const EmailPreferencesScreen())),
        ListTile(
            leading: const Icon(Icons.help_outline_rounded),
            title: const Text('Help and support'),
            onTap: () => go(const HelpScreen())),
        const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: SupportEmailCard()),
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
          title: const Text('Close account',
              style: TextStyle(color: Brand.danger)),
          onTap: () => go(const DeactivateAccountScreen()),
        ),
        const SizedBox(height: 24),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(text.toUpperCase(),
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Brand.muted,
                letterSpacing: 0.8)),
      );
}
