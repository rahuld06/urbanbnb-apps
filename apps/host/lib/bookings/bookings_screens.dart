import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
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
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Bookings'),
          actions: [
            IconButton(
              tooltip: 'Scan check-in code',
              icon: const Icon(Icons.qr_code_scanner_rounded),
              onPressed: () => scanAndCheckIn(context),
            ),
          ],
          bottom: TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [for (final t in _tabs.values) Tab(text: t)]),
        ),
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
              ),
            ),
    );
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
          child: Row(children: [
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
                    style: const TextStyle(color: Brand.muted)),
                Text('${dateRange(b.checkIn, b.checkOut)} · ${plural(b.guests, 'guest')}',
                    style: const TextStyle(fontSize: 13)),
                if (b.status == 'requested' && b.hostResponseDueAt != null)
                  Text('Answer by ${dateTime(b.hostResponseDueAt!)}',
                      style: const TextStyle(color: Brand.vault, fontSize: 12, fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class HostBookingScreen extends StatefulWidget {
  const HostBookingScreen({super.key, required this.reference});
  final String reference;

  @override
  State<HostBookingScreen> createState() => _HostBookingScreenState();
}

class _HostBookingScreenState extends State<HostBookingScreen> {
  final _key = GlobalKey<AsyncViewState<Booking>>();

  ApiClient get _api => context.read<Session>().api;

  Future<Booking> _load() async {
    final res = (await _api.get('/host/bookings/${widget.reference}') as Map).cast<String, dynamic>();
    return Booking(((res['data'] ?? res) as Map).cast<String, dynamic>());
  }

  Future<void> _approve() async {
    if (!await confirm(context, 'Accept this booking?',
        'The guest\'s payment is captured into escrow and the dates are yours to host.', yes: 'Accept')) {
      return;
    }
    try {
      await _api.post('/host/booking-requests/${widget.reference}/approve');
      if (mounted) showSnack(context, 'Accepted. The guest has been told.');
      _key.currentState?.reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  Future<void> _decline() async {
    final reason = await promptText(context, 'Decline this request?',
        hint: 'A short reason for the guest (optional)', action: 'Decline');
    if (reason == null) return;
    try {
      await _api.post('/host/booking-requests/${widget.reference}/decline', {'reason': reason.isEmpty ? null : reason});
      if (mounted) showSnack(context, 'Declined. The guest\'s payment hold is released.');
      _key.currentState?.reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  Future<void> _checkIn() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.qr_code_scanner_rounded),
            title: const Text('Scan the guest\'s QR code'),
            onTap: () => Navigator.pop(c, 'scan'),
          ),
          ListTile(
            leading: const Icon(Icons.keyboard_outlined),
            title: const Text('Type the 10-character code'),
            onTap: () => Navigator.pop(c, 'type'),
          ),
        ]),
      ),
    );
    if (!mounted || choice == null) return;
    String? code;
    if (choice == 'scan') {
      final scanned = await Navigator.push<CheckInScan>(context, MaterialPageRoute(builder: (_) => const ScanScreen()));
      if (scanned == null) return;
      if (scanned.reference != widget.reference) {
        if (mounted) showSnack(context, 'That code is for booking ${scanned.reference}, not this one.', error: true);
        return;
      }
      code = scanned.code;
    } else {
      code = await promptText(context, 'Enter check-in code', hint: 'e.g. K7Q2MZ9XRT', action: 'Check in', maxLines: 1);
    }
    if (code == null || code.isEmpty || !mounted) return;
    await _submitCode(context, widget.reference, code);
    _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.reference)),
      body: AsyncView<Booking>(
        key: _key,
        load: _load,
        builder: (context, b, reload) {
          final e = b.escrow;
          final today = DateTime.now();
          final arrivalReached = !DateTime(today.year, today.month, today.day).isBefore(b.checkIn);
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                Avatar(initials: (b.guestName ?? '?').isEmpty ? '?' : b.guestName![0].toUpperCase(), size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(b.guestName ?? 'Guest', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    if (b.guestVerified)
                      const Row(children: [
                        Icon(Icons.verified_rounded, size: 16, color: Brand.greenDeep),
                        SizedBox(width: 4),
                        Text('Identity verified', style: TextStyle(color: Brand.muted)),
                      ]),
                  ]),
                ),
                StatusChip(bookingStatusLabel(b.status), tone: toneForBooking(b.status)),
              ]),
              const Divider(height: 28),
              InfoRow('Place', b.listing?.title ?? ''),
              InfoRow('Check-in', weekdayDate(b.checkIn)),
              InfoRow('Check-out', weekdayDate(b.checkOut)),
              InfoRow('Guests', plural(b.guests, 'guest')),
              InfoRow('Nights', '${b.nights}'),
              if (b.checkedInAt != null) InfoRow('Checked in', dateTime(b.checkedInAt!)),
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
                        style: const TextStyle(color: Brand.vault, fontWeight: FontWeight.w700)),
                  ),
                BusyButton(label: 'Accept booking', icon: Icons.check_rounded, onPressed: _approve),
                const SizedBox(height: 10),
                BusyButton(label: 'Decline', outlined: true, onPressed: _decline),
              ],
              if (b.status == 'confirmed') ...[
                BusyButton(
                  label: arrivalReached ? 'Check the guest in' : 'Check-in opens on ${dayMonth(b.checkIn)}',
                  icon: Icons.qr_code_scanner_rounded,
                  onPressed: arrivalReached ? _checkIn : null,
                ),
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

class CheckInScan {
  CheckInScan(this.reference, this.code);
  final String reference;
  final String code;
}

/// Camera screen that reads the guest's "URBANBNB|reference|code" QR.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  bool _done = false;
  bool _warned = false;

  /// "URBANBNB|UB-ABC123|K7Q2MZ9XRT" (app and website), or "UB-ABC123|K7Q2MZ9XRT".
  static CheckInScan? parse(String raw) {
    final parts = raw.trim().split('|').map((p) => p.trim()).toList();
    if (parts.length == 3 && parts[0].toUpperCase() == 'URBANBNB') parts.removeAt(0);
    if (parts.length != 2) return null;
    final ref = parts[0].toUpperCase();
    final code = parts[1].toUpperCase();
    if (!ref.startsWith('UB-') || code.length != 10) return null;
    return CheckInScan(ref, code);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan check-in code')),
      body: Stack(children: [
        MobileScanner(
          controller: _controller,
          errorBuilder: (context, error, child) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                error.errorCode == MobileScannerErrorCode.permissionDenied
                    ? 'Camera access is off. Allow the camera for UrbanBnB Host in your phone settings, '
                        'or go back and type the 10-character code.'
                    : 'The camera could not start. Go back and type the 10-character code instead.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
          onDetect: (capture) {
            if (_done) return;
            for (final barcode in capture.barcodes) {
              final scan = parse(barcode.rawValue ?? '');
              if (scan != null) {
                _done = true;
                Navigator.pop(context, scan);
                return;
              }
            }
            if (!_warned && capture.barcodes.isNotEmpty) {
              _warned = true;
              showSnack(context, 'That is not an UrbanBnB check-in code. Ask the guest to open '
                  'Trips → their booking → Check-in code.', error: true);
            }
          },
        ),
        const Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Point the camera at the QR code on the guest\'s phone.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ),
      ]),
    );
  }
}

Future<void> _submitCode(BuildContext context, String reference, String code) async {
  try {
    await context.read<Session>().api.post('/host/bookings/$reference/check-in', {'code': code.trim().toUpperCase()});
    if (context.mounted) showSnack(context, 'Checked in. Your payout is released 24 hours after check-out if all is well.');
  } catch (e) {
    if (context.mounted) showSnack(context, errorText(e), error: true);
  }
}

/// Scan from anywhere (dashboard, bookings): the QR says which booking it is.
Future<void> scanAndCheckIn(BuildContext context) async {
  final scanned = await Navigator.push<CheckInScan>(context, MaterialPageRoute(builder: (_) => const ScanScreen()));
  if (scanned == null || !context.mounted) return;
  if (!await confirm(context, 'Check in booking ${scanned.reference}?',
      'This confirms the guest has arrived and starts the 24-hour payout window.', yes: 'Check in')) {
    return;
  }
  if (context.mounted) await _submitCode(context, scanned.reference, scanned.code);
}
