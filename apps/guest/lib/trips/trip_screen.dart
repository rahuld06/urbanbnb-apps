import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import '../booking/checkout_screen.dart';

/// One booking: status, address, money, and everything the guest can do with it.
class TripScreen extends StatefulWidget {
  const TripScreen({super.key, required this.reference});
  final String reference;

  @override
  State<TripScreen> createState() => _TripScreenState();
}

class _TripScreenState extends State<TripScreen> {
  final _key = GlobalKey<AsyncViewState<Booking>>();

  ApiClient get _api => context.read<Session>().api;

  Future<Booking> _load() async {
    final res = (await _api.get('/customer/bookings/${widget.reference}') as Map).cast<String, dynamic>();
    return Booking(((res['data'] ?? res) as Map).cast<String, dynamic>());
  }

  Future<void> _cancel(Booking b) async {
    final reason = await promptText(context, 'Cancel this booking?',
        note: b.cancelNote, hint: 'Reason (optional)', action: 'Cancel booking');
    if (reason == null) return;
    try {
      await _api.post('/customer/bookings/${b.reference}/cancel', {'reason': reason.isEmpty ? null : reason});
      if (mounted) showSnack(context, 'Booking cancelled. Any refund due is on its way.');
      _key.currentState?.reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  /// At the door: scan the host's QR, check the room, confirm.
  Future<void> _checkIn(Booking b) async {
    final code = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => DoorScanScreen(
        prefix: 'URBANBNB-IN', reference: b.reference, hint: "Scan the QR on your host's phone or check-in page.")));
    if (code == null || !mounted) return;
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => DoorChecklistScreen(
          title: 'Check the room',
          kind: 'check_in',
          code: code,
          submit: (answers, notes, _) => _api.post('/customer/bookings/${b.reference}/check-in',
              {'code': code, 'check': answers, if (notes.isNotEmpty) 'notes': notes}),
        )));
    if (ok == true && mounted) {
      showSnack(context, 'You are checked in. Enjoy your stay!');
      _key.currentState?.reload();
    }
  }

  Future<void> _documents(Booking b) async {
    try {
      final d = (await _api.get('/customer/bookings/${b.reference}/documents') as Map).cast<String, dynamic>();
      if (!mounted) return;
      final invoices = (d['invoices'] as List? ?? const []).cast<Map>();
      showModalBottomSheet(
        context: context,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: const Text('Trip sheet'),
              subtitle: const Text('Dates, address, check-in details'),
              onTap: () => openUrl(context, '${d['trip_sheet']}'),
            ),
            ListTile(
              leading: const Icon(Icons.event_outlined),
              title: const Text('Add to calendar'),
              onTap: () => openUrl(context, '${d['calendar']}', external: true),
            ),
            for (final inv in invoices)
              ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text('${inv['type'] == 'credit_note' ? 'Credit note' : 'Invoice'} ${inv['number']}'),
                subtitle: Text(money((inv['total_minor'] as num?)?.toInt() ?? 0)),
                onTap: () => openUrl(context, '${inv['url']}'),
              ),
          ]),
        ),
      );
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.reference)),
      body: AsyncView<Booking>(
        skeleton: const SkeletonList(children: [
          AspectRatio(aspectRatio: 16 / 9, child: SkeletonBox(radius: 16)),
          SizedBox(height: 12),
          SkeletonText(width: 240, size: 22, lineHeight: 1.27),
          SkeletonText(width: 140),
          SizedBox(height: 10),
          SkeletonChip(),
          SizedBox(height: 8),
          SkeletonText(lines: 2),
          Divider(height: 28),
          SkeletonRepeat(4, SkeletonInfoRow()),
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
          final l = b.listing;
          final escrow = b.escrow;
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              if (l != null) ...[
                AspectRatio(aspectRatio: 16 / 9, child: NetPhoto(l.coverUrl, radius: 16)),
                const SizedBox(height: 12),
                Text(l.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                if (b.hostName != null) Text('Hosted by ${b.hostName}', style: TextStyle(color: context.muted)),
              ],
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: StatusChip(bookingStatusLabel(b.status), tone: toneForBooking(b.status)),
              ),
              const SizedBox(height: 8),
              _statusExplainer(b),
              const Divider(height: 28),
              InfoRow('Check-in', '${weekdayDate(b.checkIn)}${l?.checkInTime != null ? ', after ${l!.checkInTime}' : ''}'),
              InfoRow('Check-out', '${weekdayDate(b.checkOut)}${l?.checkOutTime != null ? ', by ${l!.checkOutTime}' : ''}'),
              InfoRow('Guests', plural(b.guests, 'guest')),
              if (b.address != null) ...[
                const SizedBox(height: 8),
                Text('Address', style: TextStyle(color: context.muted)),
                Text(b.address!, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (b.directionsUrl != null)
                  TextButton.icon(
                    onPressed: () => openUrl(context, b.directionsUrl!, external: true),
                    icon: const Icon(Icons.directions_outlined),
                    label: const Text('Get directions'),
                  ),
              ] else if (l != null)
                InfoRow('Area', l.area),
              const Divider(height: 28),
              InfoRow('${money(b.nightlyRateMinor)} × ${plural(b.nights, 'night')}', money(b.subtotalMinor)),
              if (b.extraGuestFeeMinor > 0) InfoRow('Extra guests', money(b.extraGuestFeeMinor)),
              if (b.cleaningFeeMinor > 0) InfoRow('Cleaning fee', money(b.cleaningFeeMinor)),
              InfoRow('Service fee', money(b.serviceFeeMinor)),
              if (b.feeGstMinor > 0) InfoRow('GST on service fee', money(b.feeGstMinor)),
              if (b.roomGstMinor > 0)
                InfoRow('GST on stay (${percentFromBps(b.roomGstRateBps)}%)', money(b.roomGstMinor)),
              if (b.securityDepositMinor > 0) InfoRow('Refundable security deposit', money(b.securityDepositMinor)),
              InfoRow(b.isPaid ? 'Total paid' : 'Total', money(b.totalMinor), bold: true),
              if (b.paymentStatusLabel.isNotEmpty)
                InfoRow('Payment', b.paymentStatusLabel)
              else if (escrow != null)
                InfoRow('Payment', escrowStatusLabel(escrow.status)),
              const SizedBox(height: 20),

              // Actions
              if (b.status == 'confirmed')
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: BusyButton(
                    label: 'Check in (scan host QR)',
                    icon: Icons.qr_code_scanner_rounded,
                    onPressed: () => _checkIn(b),
                  ),
                ),
              if (b.status == 'checked_in' && b.checkedOutAt == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: BusyButton(
                    label: 'Show check-out QR',
                    icon: Icons.qr_code_2_rounded,
                    onPressed: () async => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => ShowQrScreen(
                                  title: 'Check-out QR',
                                  explain: 'When you leave, your host scans this and checks the room. You get a copy of their check.',
                                  load: () async => (await _api.get('/customer/bookings/${b.reference}/check-out-code') as Map)
                                      .cast<String, dynamic>(),
                                ))),
                  ),
                ),
              if (b.inspections.isNotEmpty) ...[
                InspectionsView(inspections: b.inspections),
                const SizedBox(height: 10),
              ],
              if (b.canReview)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: BusyButton(
                    label: 'Review your stay',
                    icon: Icons.rate_review_outlined,
                    onPressed: () async {
                      final ok = await Navigator.push<bool>(
                          context, MaterialPageRoute(builder: (_) => ReviewFormScreen(booking: b)));
                      if (ok == true) reload();
                    },
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => ThreadScreen(bookingReference: b.reference))),
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: const Text('Message host'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _documents(b),
                icon: const Icon(Icons.description_outlined),
                label: const Text('Trip sheet and receipts'),
              ),
              if (['confirmed', 'checked_in'].contains(b.status)) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await Navigator.push<bool>(
                        context, MaterialPageRoute(builder: (_) => DisputeScreen(reference: b.reference)));
                    if (ok == true) reload();
                  },
                  icon: const Icon(Icons.report_gmailerrorred_outlined),
                  label: const Text('Report a problem with the stay'),
                ),
              ],
              if (b.status == 'pending_payment' && b.listing != null) ...[
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: () async {
                    await Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => CheckoutScreen(
                                  listing: b.listing!,
                                  dates: DateTimeRange(start: b.checkIn, end: b.checkOut),
                                  adults: b.guests,
                                  unitId: b.unitId,
                                  unpaid: b,
                                )));
                    reload();
                  },
                  icon: const Icon(Icons.lock_outline_rounded),
                  label: Text('Finish paying ${money(b.totalMinor)}'),
                ),
              ],
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => NewTicketScreen(bookingReference: b.reference))),
                icon: const Icon(Icons.support_agent_rounded),
                label: const Text('Contact UrbanBnB support'),
              ),
              const SizedBox(height: 10),
              const SupportEmailCard(),
              if (['pending_payment', 'requested', 'confirmed'].contains(b.status)) ...[
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => _cancel(b),
                  style: TextButton.styleFrom(foregroundColor: Brand.danger),
                  child: const Text('Cancel booking'),
                ),
              ],
              if (b.cancellationReason != null && b.isCancelled)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Reason: ${b.cancellationReason}', style: TextStyle(color: context.muted)),
                ),
              const SizedBox(height: 24),
            ]),
          );
        },
      ),
    );
  }

  Widget _statusExplainer(Booking b) {
    final text = switch (b.status) {
      'pending_payment' => 'Finish paying to send your request. Unpaid requests are released after a few minutes.',
      'requested' => b.hostResponseDueAt != null
          ? 'Your host has until ${dateTime(b.hostResponseDueAt!)} to accept. Nothing is charged unless they do.'
          : 'Waiting for your host to accept. Nothing is charged unless they do.',
      'confirmed' => 'You are all set. When you arrive, tap "Check in", scan the QR your host shows you and check the room.',
      'checked_in' => b.checkedOutAt != null
          ? 'Your host has checked you out. Thanks for staying!'
          : 'Enjoy your stay. If something is wrong, report it within ${context.watch<Session>().problemReportHours} hours of check-in so we can hold the payment. When you leave, show your check-out QR.',
      'completed' => 'Hope you had a great stay.',
      'declined' => 'The host could not take this booking. The hold on your payment has been released.',
      'expired' => 'The host did not respond in time. The hold on your payment has been released.',
      'cancelled' => 'This booking was cancelled. Any payment is being refunded.',
      _ => '',
    };
    return text.isEmpty ? const SizedBox.shrink() : Text(text, style: TextStyle(color: context.muted));
  }
}

class ReviewFormScreen extends StatefulWidget {
  const ReviewFormScreen({super.key, required this.booking});
  final Booking booking;

  @override
  State<ReviewFormScreen> createState() => _ReviewFormScreenState();
}

class _ReviewFormScreenState extends State<ReviewFormScreen> {
  int _rating = 0;
  final Map<String, int> _scores = {};
  final _comment = TextEditingController();
  final _private = TextEditingController();
  ApiException? _error;

  static const _aspects = {
    'cleanliness': 'Cleanliness',
    'accuracy': 'Accuracy',
    'check_in': 'Check-in',
    'communication': 'Communication',
    'location': 'Location',
    'value': 'Value',
  };

  Widget _stars(int value, void Function(int) onTap, {double size = 32}) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
          5,
          (i) => IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => onTap(i + 1),
            icon: Icon(i < value ? Icons.star_rounded : Icons.star_outline_rounded, color: Brand.gold, size: size),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Review your stay')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text(widget.booking.listing?.title ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        const SizedBox(height: 16),
        const Text('Overall'),
        _stars(_rating, (v) => setState(() => _rating = v), size: 40),
        if (_error?.field('rating') != null) Text(_error!.field('rating')!, style: const TextStyle(color: Brand.danger)),
        const SizedBox(height: 8),
        for (final e in _aspects.entries)
          Row(children: [
            Expanded(child: Text(e.value)),
            _stars(_scores[e.key] ?? 0, (v) => setState(() => _scores[e.key] = v), size: 24),
          ]),
        const SizedBox(height: 12),
        TextField(
          controller: _comment,
          minLines: 4,
          maxLines: 8,
          decoration: InputDecoration(
            labelText: 'Tell the next guest about it',
            alignLabelWithHint: true,
            errorText: _error?.field('comment'),
            errorMaxLines: 2,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _private,
          minLines: 2,
          maxLines: 5,
          decoration: const InputDecoration(labelText: 'Private note to the host (optional)', alignLabelWithHint: true),
        ),
        if (_error != null && _error!.fieldErrors.isEmpty)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!.message, style: const TextStyle(color: Brand.danger))),
        const SizedBox(height: 24),
        BusyButton(
          label: 'Publish review',
          onPressed: () async {
            setState(() => _error = null);
            try {
              await context.read<Session>().api.post('/customer/bookings/${widget.booking.reference}/review', {
                'rating': _rating,
                ..._scores,
                'comment': _comment.text.trim(),
                if (_private.text.trim().isNotEmpty) 'private_feedback': _private.text.trim(),
              });
              if (context.mounted) {
                showSnack(context, 'Thank you. Your review is on the listing now.');
                Navigator.pop(context, true);
              }
            } on ApiException catch (e) {
              setState(() => _error = e);
            }
          },
        ),
      ]),
    );
  }
}

/// Raise a dispute: freezes the payment so it does not reach the host.
class DisputeScreen extends StatefulWidget {
  const DisputeScreen({super.key, required this.reference});
  final String reference;

  @override
  State<DisputeScreen> createState() => _DisputeScreenState();
}

class _DisputeScreenState extends State<DisputeScreen> {
  String? _reason;
  final _text = TextEditingController();
  final List<XFile> _photos = [];
  ApiException? _error;

  @override
  Widget build(BuildContext context) {
    final reasons = context.read<Session>().meta?.disputeReasons ?? const <Option>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Report a problem')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: context.vaultWash, borderRadius: BorderRadius.circular(14)),
          child: Text(
            'Reporting a problem within ${context.watch<Session>().problemReportHours} hours of check-in puts the payment on hold. '
            'Our team reviews the evidence from both sides and decides what is fair.',
            style: TextStyle(color: context.vault),
          ),
        ),
        const SizedBox(height: 16),
        for (final r in reasons)
          RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            value: r.value,
            groupValue: _reason,
            title: Text(r.label),
            onChanged: (v) => setState(() => _reason = v),
          ),
        if (_error?.field('reason_code') != null)
          Text(_error!.field('reason_code')!, style: const TextStyle(color: Brand.danger)),
        const SizedBox(height: 8),
        TextField(
          controller: _text,
          minLines: 4,
          maxLines: 10,
          decoration: InputDecoration(
            labelText: 'What went wrong?',
            alignLabelWithHint: true,
            errorText: _error?.field('description'),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in _photos) Chip(label: Text(p.name), onDeleted: () => setState(() => _photos.remove(p))),
          if (_photos.length < 10)
            ActionChip(
              avatar: const Icon(Icons.photo_camera_outlined, size: 18),
              label: const Text('Add photos'),
              onPressed: () async {
                final picked = await ImagePicker().pickMultiImage(imageQuality: 80, maxWidth: 2000);
                setState(() => _photos.addAll(picked.take(10 - _photos.length)));
              },
            ),
        ]),
        if (_error != null && _error!.fieldErrors.isEmpty)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!.message, style: const TextStyle(color: Brand.danger))),
        const SizedBox(height: 24),
        BusyButton(
          label: 'Report and hold payment',
          onPressed: () async {
            setState(() => _error = null);
            try {
              await context.read<Session>().api.upload('/customer/bookings/${widget.reference}/disputes', fields: {
                'reason_code': _reason ?? '',
                'description': _text.text.trim(),
              }, files: [
                for (final p in _photos) UploadFile('evidence[]', p.path, filename: p.name),
              ]);
              if (context.mounted) {
                showSnack(context, 'Reported. The payment is on hold while we review it.');
                Navigator.pop(context, true);
              }
            } on ApiException catch (e) {
              setState(() => _error = e);
            }
          },
        ),
      ]),
    );
  }
}
