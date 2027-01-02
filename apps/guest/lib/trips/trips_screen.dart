import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import 'trip_screen.dart';

class TripsScreen extends StatefulWidget {
  const TripsScreen({super.key});

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  List<Booking>? _all;
  Object? _error;
  bool _wasSignedIn = false;

  Future<void> _load() async {
    final session = context.read<Session>();
    if (!session.signedIn) return;
    try {
      final items = <Booking>[];
      var page = 1;
      while (page > 0 && page < 6) {
        final res = PageResult.parse(
            await session.api.get('/customer/bookings', query: {'page': page}),
            Booking.new);
        items.addAll(res.items);
        page = res.nextPage ?? 0;
      }
      if (mounted) {
        setState(() {
          _all = items;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    if (session.signedIn != _wasSignedIn) {
      _wasSignedIn = session.signedIn;
      _all = null;
      if (_wasSignedIn) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _load());
      }
    }

    Widget body;
    if (!session.signedIn) {
      body = EmptyState(
        icon: Icons.luggage_outlined,
        title: 'Your trips live here',
        message: 'Sign in to see bookings, check-in codes and receipts.',
        action: FilledButton(
            onPressed: () => requireSignIn(context),
            child: const Text('Sign in')),
      );
    } else if (_all == null && _error != null) {
      body = ErrorRetry(message: errorText(_error!), onRetry: _load);
    } else if (_all == null) {
      body = _tabs(List.filled(
          3,
          SkeletonList(
            separator: const SizedBox(height: 12),
            children: List.filled(
                6, const SkeletonPhotoCard(photoHeight: 110, lines: 3)),
          )));
    } else {
      final upcoming = _all!
          .where((b) => b.isUpcoming || b.status == 'checked_in')
          .toList()
        ..sort((a, b) => a.checkIn.compareTo(b.checkIn));
      final past = _all!.where((b) => b.status == 'completed').toList();
      final cancelled = _all!.where((b) => b.isCancelled).toList();
      body = _tabs([
        _TripList(
            trips: upcoming,
            onRefresh: _load,
            empty: 'No upcoming trips. Time to plan one?'),
        _TripList(
            trips: past,
            onRefresh: _load,
            empty: 'Trips you have finished appear here.'),
        _TripList(
            trips: cancelled,
            onRefresh: _load,
            empty: 'Nothing cancelled.'),
      ]);
    }

    final page = HillPage(
      header: HillHeader(
        title: 'Your trips',
        height: 176,
        bottom: body is TabBarView ? HillTabs(['Upcoming', 'Past', 'Cancelled']) : null,
      ),
      body: body,
    );
    return DefaultTabController(length: 3, child: page);
  }

  /// The tabs show while trips load too, so they do not jump into place.
  Widget _tabs(List<Widget> pages) => TabBarView(children: pages);
}

class _TripList extends StatelessWidget {
  const _TripList(
      {required this.trips, required this.onRefresh, required this.empty});
  final List<Booking> trips;
  final Future<void> Function() onRefresh;
  final String empty;

  @override
  Widget build(BuildContext context) {
    if (trips.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(children: [
          SizedBox(
              height: 400,
              child: EmptyState(icon: Icons.luggage_outlined, title: empty))
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: trips.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final b = trips[i];
          return _TripCard(b, big: i == 0 && b.isActive, onBack: onRefresh);
        },
      ),
    );
  }
}

/// The next trip gets a large photo, a countdown and its dates; the others one row each.
class _TripCard extends StatelessWidget {
  const _TripCard(this.b, {required this.big, required this.onBack});
  final Booking b;
  final bool big;
  final Future<void> Function() onBack;

  String? get _countdown {
    if (b.status != 'confirmed') return null;
    final now = DateTime.now();
    final days = DateTime.utc(b.checkIn.year, b.checkIn.month, b.checkIn.day)
        .difference(DateTime.utc(now.year, now.month, now.day))
        .inDays;
    return switch (days) { 0 => 'Today', 1 => 'Tomorrow', > 1 => '$days days to go', _ => null };
  }

  @override
  Widget build(BuildContext context) {
    final title = Text(b.listing?.title ?? b.reference,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: big ? 19 : 16, letterSpacing: -0.3));
    final area = b.listing?.area ?? '';
    final countdown = _countdown;
    final details = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      StatusChip(bookingStatusLabel(b.status), tone: toneForBooking(b.status)),
      const SizedBox(height: 6),
      title,
      if (!big) Text(dateRange(b.checkIn, b.checkOut), style: TextStyle(color: context.muted)),
      if (area.isNotEmpty)
        Text(area,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.muted, fontSize: 13)),
      if (big) ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            for (final (label, day) in [('Check-in', b.checkIn), ('Check-out', b.checkOut)])
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: TextStyle(color: context.muted, fontSize: 13)),
                  Text(weekdayDate(day), style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
              ),
          ]),
        ),
        if (b.escrow?.status == 'held_in_escrow')
          Padding(
            padding: EdgeInsets.only(top: 12),
            child: Row(children: [
              Icon(Icons.lock_outline_rounded, size: 18, color: context.vault),
              SizedBox(width: 8),
              Expanded(
                child: Text('Your payment is held until the stay is over',
                    style: TextStyle(color: context.vault, fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
      ],
      if (b.canReview)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('Leave a review',
              style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)),
        ),
    ]);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => TripScreen(reference: b.reference)));
          onBack();
        },
        child: big
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Stack(children: [
                  NetPhoto(b.listing?.coverUrl, height: 160, width: double.infinity, radius: 0),
                  if (countdown != null)
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration:
                            BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                        child: Text(countdown,
                            style: const TextStyle(color: Brand.ink, fontWeight: FontWeight.w700, fontSize: 13)),
                      ),
                    ),
                ]),
                Padding(padding: const EdgeInsets.all(16), child: details),
              ])
            : Row(children: [
                NetPhoto(b.listing?.coverUrl, width: 112, height: 124, radius: 0),
                Expanded(child: Padding(padding: const EdgeInsets.all(12), child: details)),
              ]),
      ),
    );
  }
}
