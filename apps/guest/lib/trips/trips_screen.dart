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

    return Scaffold(
      appBar: AppBar(title: const Text('Trips')),
      body: body,
    );
  }

  /// The tabs show while trips load too, so they do not jump into place.
  Widget _tabs(List<Widget> pages) => DefaultTabController(
        length: 3,
        child: Column(children: [
          const TabBar(tabs: [
            Tab(text: 'Upcoming'),
            Tab(text: 'Past'),
            Tab(text: 'Cancelled')
          ]),
          Expanded(child: TabBarView(children: pages)),
        ]),
      );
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
          return Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () async {
                await Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => TripScreen(reference: b.reference)));
                onRefresh();
              },
              child: Row(children: [
                SizedBox(
                    width: 110,
                    height: 110,
                    child: NetPhoto(b.listing?.coverUrl, radius: 0)),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StatusChip(bookingStatusLabel(b.status),
                              tone: toneForBooking(b.status)),
                          const SizedBox(height: 6),
                          Text(b.listing?.title ?? b.reference,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                          Text(dateRange(b.checkIn, b.checkOut),
                              style: const TextStyle(color: Brand.muted)),
                          Text(b.listing?.area ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Brand.muted, fontSize: 13)),
                          if (b.canReview)
                            const Padding(
                              padding: EdgeInsets.only(top: 4),
                              child: Text('Leave a review',
                                  style: TextStyle(
                                      color: Brand.greenDeep,
                                      fontWeight: FontWeight.w700)),
                            ),
                        ]),
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}
