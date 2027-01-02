import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

/// All bookings, by stage.
class BookingsScreen extends StatelessWidget {
  const BookingsScreen({super.key});

  static const _tabs = {
    'requests': 'Requests',
    'upcoming': 'Upcoming',
    'current': 'Staying now',
    'past': 'Past',
    'cancelled': 'Cancelled',
  };

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: _tabs.length,
      child: HillPage(
        header: HillHeader(title: 'Bookings', height: 176, bottom: HillTabs([..._tabs.values], scrolls: true)),
        body: TabBarView(children: [for (final f in _tabs.keys) _BookingList(filter: f)]),
      ),
    );
  }
}

class _BookingList extends StatefulWidget {
  const _BookingList({required this.filter});
  final String filter;

  @override
  State<_BookingList> createState() => _BookingListState();
}

class _BookingListState extends State<_BookingList> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final api = context.read<Session>().api;
    return AsyncView<List<Booking>>(
      skeleton: SkeletonList(children: List.filled(7, const HostBookingCardSkeleton())),
      load: () async => PageResult.parse(await api.get('/host/bookings', query: {'filter': widget.filter}), Booking.new).items,
      builder: (context, items, reload) => items.isEmpty
          ? RefreshIndicator(
              onRefresh: reload,
              child: ListView(children: const [
                SizedBox(height: 420, child: EmptyState(icon: Icons.event_available_outlined, title: 'Nothing here')),
              ]),
            )
          : RefreshIndicator(
              onRefresh: reload,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [for (final b in items) HostBookingCard(booking: b, onChanged: reload)],
              ).softEntrance(context),
            ),
    );
  }
}

/// Asks first. True once the server has accepted it.
Future<bool> acceptRequest(BuildContext context, String reference) async {
  if (!await confirm(context, 'Accept this booking?',
      'The guest\'s payment is captured into escrow and the dates are yours to host.', yes: 'Accept')) {
    return false;
  }
  if (!context.mounted) return false;
  return _answer(context, reference, 'approve', null, 'Accepted. The guest has been told.');
}

/// Asks for an optional reason first. True once the server has declined it.
Future<bool> declineRequest(BuildContext context, String reference) async {
  final reason = await promptText(context, 'Decline this request?',
      hint: 'A short reason for the guest (optional)', action: 'Decline');
  if (reason == null || !context.mounted) return false;
  return _answer(context, reference, 'decline', {'reason': reason.isEmpty ? null : reason},
      'Declined. The guest\'s payment hold is released.');
}

Future<bool> _answer(
    BuildContext context, String reference, String answer, Map<String, dynamic>? body, String done) async {
  try {
    await context.read<Session>().api.post('/host/booking-requests/$reference/$answer', body);
    if (context.mounted) showSnack(context, done);
    return true;
  } catch (e) {
    if (context.mounted) showSnack(context, errorText(e), error: true);
    return false;
  }
}

class HostBookingCard extends StatelessWidget {
  const HostBookingCard({super.key, required this.booking, required this.onChanged});
  final Booking booking;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => HostBookingScreen(reference: b.reference)));
          onChanged();
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
           Row(children: [
            SizedBox(width: 64, height: 64, child: NetPhoto(b.listing?.coverUrl)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(b.guestName ?? 'Guest', style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                  StatusChip(bookingStatusLabel(b.status), tone: toneForBooking(b.status)),
                ]),
                Text(b.listing?.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: context.muted)),
                Text('${dateRange(b.checkIn, b.checkOut)} · ${plural(b.guests, 'guest')}',
                    style: const TextStyle(fontSize: 13)),
                if (b.status == 'requested' && b.hostResponseDueAt != null)
                  Text('Answer by ${dateTime(b.hostResponseDueAt!)}',
                      style: TextStyle(color: context.vault, fontSize: 12, fontWeight: FontWeight.w700)),
              ]),
            ),
           ]),
            if (b.status == 'requested') ...[
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: BusyButton(
                    label: 'Decline',
                    outlined: true,
                    onPressed: () async {
                      if (await declineRequest(context, b.reference)) await onChanged();
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BusyButton(
                    label: 'Accept',
                    onPressed: () async {
                      if (await acceptRequest(context, b.reference)) await onChanged();
                    },
                  ),
                ),
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}

/// The same shape as [HostBookingCard], shown while bookings load.
class HostBookingCardSkeleton extends StatelessWidget {
  const HostBookingCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const Card(
        margin: EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Row(children: [
            SkeletonBox(width: 64, height: 64),
            SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Expanded(child: SkeletonText(width: 110)), SkeletonChip()]),
                SkeletonText(width: 170),
                SkeletonText(width: 150, size: 13),
              ]),
            ),
          ]),
        ),
      );
}

class HostBookingScreen extends StatefulWidget {
  const HostBookingScreen({super.key, required this.reference});
  final String reference;

  @override
  State<HostBookingScreen> createState() => _HostBookingScreenState();
}

class _HostBookingScreenState extends State<HostBookingScreen> {
  final _key = GlobalKey<AsyncViewState<Booking>>();
  bool _justAccepted = false;

  ApiClient get _api => context.read<Session>().api;

  Future<Booking> _load() async {
    final res = (await _api.get('/host/bookings/${widget.reference}') as Map).cast<String, dynamic>();
    return Booking(((res['data'] ?? res) as Map).cast<String, dynamic>());
  }

  Future<void> _approve() async {
    if (!await acceptRequest(context, widget.reference)) return;
    _justAccepted = true;
    _key.currentState?.reload();
  }

  Future<void> _decline() async {
    if (await declineRequest(context, widget.reference)) _key.currentState?.reload();
  }

  /// At arrival the guest scans this QR from the host's phone.
  Future<void> _showCheckInQr() => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => ShowQrScreen(
                title: 'Check-in QR',
                explain: 'Ask the guest to open their trip in the UrbanBnB app, tap "Check in" and scan this. '
                    'They check the room, and you get their notes.',
                load: () async => (await _api.get('/host/bookings/${widget.reference}/check-in-code') as Map)
                    .cast<String, dynamic>(),
              )));

  /// When the guest leaves: scan their QR, inspect the room, add photos.
  Future<void> _checkOut() async {
    final code = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => DoorScanScreen(
        prefix: 'URBANBNB-OUT', reference: widget.reference, hint: "Scan the check-out QR on the guest's phone.")));
    if (code == null || !mounted) return;
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => DoorChecklistScreen(
          title: 'Inspect the room',
          kind: 'check_out',
          code: code,
          maxPhotos: 5,
          submit: (answers, notes, photos) => _api.upload('/host/bookings/${widget.reference}/check-out', fields: {
            'code': code,
            for (final a in answers.entries) 'check[${a.key}]': a.value ? '1' : '0',
            if (notes.isNotEmpty) 'notes': notes,
          }, files: [
            for (final p in photos) UploadFile('photos[]', p.path)
          ]),
        )));
    if (ok == true && mounted) {
      showSnack(context, 'Check-out recorded. The guest and UrbanBnB have a copy.');
      _key.currentState?.reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.reference)),
      body: AsyncView<Booking>(
        skeleton: const SkeletonList(children: [
          Row(children: [
            SkeletonBox(width: 48, height: 48, radius: 24),
            SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SkeletonText(width: 140, size: 18),
                SkeletonText(width: 110),
              ]),
            ),
            SkeletonChip(),
          ]),
          Divider(height: 28),
          SkeletonRepeat(5, SkeletonInfoRow()),
          Divider(height: 28),
          SkeletonRepeat(5, SkeletonInfoRow()),
          SizedBox(height: 20),
          SkeletonBox.button(),
          SizedBox(height: 10),
          SkeletonBox.button(),
        ]),
        key: _key,
        load: _load,
        builder: (context, b, reload) {
          final e = b.escrow;
          final still = MediaQuery.disableAnimationsOf(context);
          final today = DateTime.now();
          final arrivalReached = !DateTime(today.year, today.month, today.day).isBefore(b.checkIn);
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                Avatar(initials: (b.guestName ?? '').isEmpty ? '?' : b.guestName![0].toUpperCase(), size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(b.guestName ?? 'Guest', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    if (!b.guestVerified && b.guestKyc != null)
                      Text(b.guestKyc == 'pending' ? 'ID submitted, being checked' : 'ID not verified yet',
                          style: TextStyle(color: context.vault)),
                    if (b.guestVerified)
                      Row(children: [
                        Icon(Icons.verified_rounded, size: 16, color: Brand.greenDeep),
                        SizedBox(width: 4),
                        Text('Identity verified', style: TextStyle(color: context.muted)),
                      ]),
                  ]),
                ),
                if (_justAccepted) ...[
                  const Icon(Icons.check_circle_rounded, size: 28, color: Brand.greenDeep)
                      .animate(value: still ? 1 : 0, autoPlay: !still)
                      .fadeIn(duration: 150.ms)
                      .scaleXY(begin: 0.5, end: 1, duration: 300.ms, curve: Curves.easeOutBack),
                  const SizedBox(width: 6),
                ],
                StatusChip(bookingStatusLabel(b.status), tone: toneForBooking(b.status)),
              ]),
              const Divider(height: 28),
              InfoRow('Place', b.listing?.title ?? ''),
              InfoRow('Check-in', weekdayDate(b.checkIn)),
              InfoRow('Check-out', weekdayDate(b.checkOut)),
              InfoRow('Guests', plural(b.guests, 'guest')),
              InfoRow('Nights', '${b.nights}'),
              if (b.checkedInAt != null) InfoRow('Checked in', dateTime(b.checkedInAt!)),
              if (b.checkedOutAt != null) InfoRow('Checked out', dateTime(b.checkedOutAt!)),
              const Divider(height: 28),
              InfoRow(b.isPaid ? 'Guest paid' : 'Booking total', money(b.totalMinor)),
              if (b.paymentStatusLabel.isNotEmpty) InfoRow('Guest payment', b.paymentStatusLabel),
              if (e?.commissionMinor != null) InfoRow('UrbanBnB commission', '− ${money(e!.commissionMinor!)}'),
              if (e?.hostPayoutMinor != null) InfoRow('You receive', money(e!.hostPayoutMinor!), bold: true),
              if (e != null) InfoRow('Payment', escrowStatusLabel(e.status)),
              if (e?.releaseEligibleAt != null) InfoRow('Payout from', dateTime(e!.releaseEligibleAt!)),
              const SizedBox(height: 20),
              if (b.status == 'requested') ...[
                if (b.hostResponseDueAt != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text('Answer by ${dateTime(b.hostResponseDueAt!)} or the request expires.',
                        style: TextStyle(color: context.vault, fontWeight: FontWeight.w700)),
                  ),
                BusyButton(label: 'Accept booking', icon: Icons.check_rounded, onPressed: _approve),
                const SizedBox(height: 10),
                BusyButton(label: 'Decline', outlined: true, onPressed: _decline),
              ],
              if (b.status == 'confirmed') ...[
                BusyButton(
                  label: arrivalReached ? 'Show check-in QR' : 'Check-in opens on ${dayMonth(b.checkIn)}',
                  icon: Icons.qr_code_2_rounded,
                  onPressed: arrivalReached ? _showCheckInQr : null,
                ),
              ],
              if (b.status == 'checked_in' && b.checkedOutAt == null)
                BusyButton(label: 'Check out guest (scan QR)', icon: Icons.qr_code_scanner_rounded, onPressed: _checkOut),
              if (b.inspections.isNotEmpty) ...[
                const SizedBox(height: 10),
                InspectionsView(inspections: b.inspections),
              ],
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => ThreadScreen(bookingReference: b.reference))),
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: const Text('Message guest'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => NewTicketScreen(bookingReference: b.reference))),
                icon: const Icon(Icons.support_agent_rounded),
                label: const Text('Get help with this booking'),
              ),
            ]),
          );
        },
      ),
    );
  }
}
