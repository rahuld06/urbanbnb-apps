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

    return HillPage(
      header: HillHeader(
        title: a?.host?.displayName ?? a?.name ?? 'Menu',
        subtitle: a == null ? null : (a.needsEmail ? 'Add your email' : a.email),
        leading: a == null ? null : Avatar(url: a.avatarUrl, initials: a.initials, size: 60),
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
        const VerifyEmailBanner(),
        const SizedBox(height: 8),
        MenuGroup(title: 'Money', children: [
          MenuRow(Icons.payments_outlined, 'Earnings and payouts', onTap: () => go(const EarningsScreen())),
          MenuRow(Icons.account_balance_outlined, 'Payout account',
              subtitle: a?.host?.canReceivePayouts == true ? 'Verified' : 'Add or verify your bank account',
              onTap: () => go(const PayoutAccountScreen())),
          MenuRow(Icons.insights_outlined, 'Performance', onTap: () => go(const AnalyticsScreen())),
          MenuRow(Icons.card_giftcard_rounded, 'Refer a Host',
              subtitle: 'Share your code and earn', tone: IconTone.clay, onTap: () => go(const ReferHostScreen())),
        ]),
        MenuGroup(title: 'Hosting', children: [
          MenuRow(Icons.sync_rounded, 'Calendar sync',
              subtitle: 'Airbnb, Booking.com and others',
              tone: IconTone.pine,
              onTap: () => go(const CalendarSyncScreen())),
          MenuRow(Icons.reviews_outlined, 'Reviews', tone: IconTone.pine, onTap: () => go(const HostReviewsScreen())),
          MenuRow(Icons.badge_outlined, 'Verification documents',
              tone: IconTone.pine, onTap: () => go(const VerificationScreen())),
        ]),
        MenuGroup(title: 'Account', children: [
          MenuRow(Icons.notifications_none_rounded, 'Notifications', onTap: () => go(NotificationsScreen())),
          MenuRow(Icons.lock_outline_rounded, a?.hasPassword == true ? 'Change password' : 'Set a password',
              onTap: () =>
                  go(a?.hasPassword == true ? ChangePasswordScreen() : SetPasswordScreen())),
          MenuRow(Icons.mail_outline_rounded, 'Email preferences', onTap: () => go(EmailPreferencesScreen())),
          MenuRow(Icons.help_outline_rounded, 'Help and support', onTap: () => go(HelpScreen())),
        ]),
        Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 16), child: SupportEmailCard()),
        MenuGroup(children: [
          MenuRow(Icons.logout_rounded, 'Sign out', tone: IconTone.pine, onTap: () async {
            await SocialAuth.signOut();
            await session.logout();
          }),
          MenuRow(Icons.no_accounts_outlined, 'Close account',
              tone: IconTone.danger, onTap: () => go(DeactivateAccountScreen())),
        ]),
      ]),
    );
  }
}
