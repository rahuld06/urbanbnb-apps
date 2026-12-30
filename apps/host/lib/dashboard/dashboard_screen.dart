import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import '../bookings/bookings_screens.dart';
import '../onboarding/onboarding_screens.dart';
import '../referrals/refer_screens.dart';
import '../soft_entrance.dart';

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
    return Scaffold(
      appBar: AppBar(
        title: Text('Hello, ${name.split(' ').first}'),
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
          SkeletonStatGrid(padding: EdgeInsets.only(top: 8)),
          Card(margin: EdgeInsets.only(top: 12), child: SkeletonTile(leading: 24)),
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
            child: ListView(padding: const EdgeInsets.all(16), children: [
              const AddPhoneCard(),
              if (d['can_receive_payouts'] != true)
                Card(
                  color: Brand.vaultWash,
                  child: ListTile(
                    leading: const Icon(Icons.warning_amber_rounded, color: Brand.vault),
                    title: const Text('Add and verify your payout account'),
                    subtitle: const Text('Needed before listings can go live and before we can pay you.'),
                    onTap: () => widget.onOpenTab(4),
                  ),
                ),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.55,
                padding: const EdgeInsets.only(top: 8),
                children: [
                  StatTile(label: 'Held in escrow', value: money((d['in_escrow_minor'] as num?)?.toInt() ?? 0),
                      hint: plural((d['upcoming_payouts'] as num?)?.toInt() ?? 0, 'stay'), icon: Icons.lock_clock_outlined),
                  StatTile(label: 'Paid this year', value: money((d['released_ytd_minor'] as num?)?.toInt() ?? 0),
                      icon: Icons.payments_outlined),
                  StatTile(
                    label: 'Next payout',
                    value: next == null ? '—' : money((next['amount_minor'] as num).toInt()),
                    hint: next == null ? null : dateTime(DateTime.parse('${next['eligible_at']}').toLocal()),
                    icon: Icons.schedule_rounded,
                  ),
                  StatTile(
                    label: 'Listings live',
                    value: '${listings['approved'] ?? 0}',
                    hint: '${listings['pending'] ?? 0} in review · ${listings['draft'] ?? 0} drafts',
                    icon: Icons.home_work_outlined,
                  ),
                ],
              ),
              Card(
                margin: const EdgeInsets.only(top: 12),
                child: ListTile(
                  leading: const Icon(Icons.card_giftcard_rounded, color: Brand.greenDeep),
                  title: const Text('Refer a Host'),
                  subtitle: const Text('Share your code and earn for each new host'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReferHostScreen())),
                ),
              ),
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

class _Today {
  _Today(this.dashboard, this.requests, this.upcoming);
  final Map<String, dynamic> dashboard;
  final List<Booking> requests;
  final List<Booking> upcoming;
}
