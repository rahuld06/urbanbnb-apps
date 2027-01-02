import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import '../bookings/bookings_screens.dart';
import '../onboarding/onboarding_screens.dart';
import '../referrals/refer_screens.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.onOpenTab});
  final void Function(int tab) onOpenTab;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _key = GlobalKey<AsyncViewState<_Today>>();

  Future<_Today> _load() async {
    final api = context.read<Session>().api;
    final r = await Future.wait([
      api.get('/host/dashboard'),
      api.get('/host/bookings', query: {'filter': 'requests'}),
      api.get('/host/bookings', query: {'filter': 'upcoming'}),
    ]);
    return _Today(
      (r[0] as Map).cast<String, dynamic>(),
      PageResult.parse(r[1], Booking.new).items,
      PageResult.parse(r[2], Booking.new).items,
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final name = session.account?.host?.displayName ?? session.account?.name ?? '';
    return HillPage(
      header: HillHeader(
        title: 'Hello, ${name.split(' ').first}',
        subtitle: 'Here is how your place is doing',
        deep: true,
        height: 140,
        actions: [
          IconButton(
            icon: Badge(
              isLabelVisible: (session.account?.unreadNotifications ?? 0) > 0,
              child: const Icon(Icons.notifications_none_rounded),
            ),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(
                builder: (_) => NotificationsScreen(
                  onOpenBooking: (c, ref) =>
                      Navigator.push(c, MaterialPageRoute(builder: (_) => HostBookingScreen(reference: ref))),
                ),
              ));
              session.refreshAccount(silent: true);
            },
          ),
        ],
      ),
      body: AsyncView<_Today>(
        skeleton: const SkeletonList(children: [
          Card(child: Padding(padding: EdgeInsets.all(18), child: _MoneySkeleton())),
          Card(
            margin: EdgeInsets.only(top: 14),
            child: Column(children: [SkeletonTile(leading: 40), Divider(height: 1), SkeletonTile(leading: 40)]),
          ),
          // As tall as the "All bookings" button beside the real title.
          Padding(
            padding: EdgeInsets.fromLTRB(0, 24, 0, 8),
            child: SizedBox(
              height: 48,
              child: Row(children: [Expanded(child: SkeletonText(width: 190, size: 16)), SkeletonText(width: 84)]),
            ),
          ),
          SkeletonRepeat(4, HostBookingCardSkeleton()),
        ]),
        key: _key,
        load: _load,
        builder: (context, t, reload) {
          final d = t.dashboard;
          final next = d['next_payout'] as Map?;
          final listings = (d['listings'] as Map?) ?? const {};
          final today = DateTime.now();
          final arriving = t.upcoming
              .where((b) => b.checkIn.year == today.year && b.checkIn.month == today.month && b.checkIn.day == today.day)
              .toList();
          final soon = t.upcoming.where((b) => !arriving.contains(b)).take(5).toList();

          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
              const AddPhoneCard(),
              if (d['can_receive_payouts'] != true)
                Card(
                  color: context.vaultWash,
                  child: ListTile(
                    leading: Icon(Icons.warning_amber_rounded, color: context.vault),
                    title: const Text('Add and verify your payout account'),
                    subtitle: const Text('Needed before listings can go live and before we can pay you.'),
                    onTap: () => widget.onOpenTab(4),
                  ),
                ),
              _MoneyCard(d, next),
              MenuGroup(margin: const EdgeInsets.only(top: 14), children: [
                MenuRow(Icons.home_work_outlined, '${plural((listings['approved'] as num?)?.toInt() ?? 0, 'listing')} live',
                    subtitle: '${listings['pending'] ?? 0} in review · ${listings['draft'] ?? 0} drafts',
                    onTap: () => widget.onOpenTab(2)),
                MenuRow(Icons.card_giftcard_rounded, 'Refer a Host',
                    subtitle: 'Share your code and earn for each new host',
                    tone: IconTone.clay,
                    onTap: () =>
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const ReferHostScreen()))),
              ]),
              SectionTitle(
                t.requests.isEmpty ? 'No requests waiting' : 'Requests to answer (${t.requests.length})',
                padding: const EdgeInsets.fromLTRB(0, 24, 0, 8),
                trailing: TextButton(onPressed: () => widget.onOpenTab(1), child: const Text('All bookings')),
              ),
              for (final b in t.requests.take(5)) HostBookingCard(booking: b, onChanged: reload),
              if (arriving.isNotEmpty) ...[
                const SectionTitle('Arriving today', padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
                for (final b in arriving) HostBookingCard(booking: b, onChanged: reload),
              ],
              if (soon.isNotEmpty) ...[
                const SectionTitle('Coming up', padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
                for (final b in soon) HostBookingCard(booking: b, onChanged: reload),
              ],
              if (t.requests.isEmpty && t.upcoming.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 24),
                  child: EmptyState(
                    icon: Icons.wb_sunny_outlined,
                    title: 'All quiet',
                    message: 'New booking requests appear here. Make sure your calendar is up to date so guests can book.',
                  ),
                ),
            ]).softEntrance(context),
          );
        },
      ),
    );
  }
}

/// The next payout, with what is held and what has been paid under it.
class _MoneyCard extends StatelessWidget {
  const _MoneyCard(this.d, this.next);
  final Map<String, dynamic> d;
  final Map? next;

  int _minor(String key) => (d[key] as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) {
    final quiet = TextStyle(color: context.muted, fontSize: 13);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Next payout', style: quiet),
          const SizedBox(height: 2),
          if (next == null)
            const Text('Nothing due yet', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800))
          else ...[
            Text(money((next!['amount_minor'] as num).toInt()),
                style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 32,
                    height: 1.15,
                    letterSpacing: -0.8,
                    fontWeight: FontWeight.w800)),
            Text(dateTime(DateTime.parse('${next!['eligible_at']}').toLocal()), style: quiet),
          ],
          const Divider(height: 28),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (label, value, hint, colour) in [
              ('Held', _minor('in_escrow_minor'), plural(_minor('upcoming_payouts'), 'stay'), context.vault),
              ('Paid this year', _minor('released_ytd_minor'), null, Brand.green),
            ])
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.circle, size: 9, color: colour),
                    const SizedBox(width: 6),
                    Flexible(child: Text(label, style: quiet)),
                  ]),
                  Text(money(value), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  if (hint != null) Text(hint, style: quiet),
                ]),
              ),
          ]),
        ]),
      ),
    );
  }
}

/// The same shape as [_MoneyCard], shown while it loads.
class _MoneySkeleton extends StatelessWidget {
  const _MoneySkeleton();

  @override
  Widget build(BuildContext context) => const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SkeletonText(width: 80, size: 13),
        SkeletonText(width: 150, size: 32),
        SkeletonText(width: 110, size: 13),
        SizedBox(height: 28),
        Row(children: [
          Expanded(child: SkeletonText(width: 80, size: 17)),
          Expanded(child: SkeletonText(width: 80, size: 17)),
        ]),
        SkeletonText(width: 50, size: 13),
      ]);
}

class _Today {
  _Today(this.dashboard, this.requests, this.upcoming);
  final Map<String, dynamic> dashboard;
  final List<Booking> requests;
  final List<Booking> upcoming;
}
