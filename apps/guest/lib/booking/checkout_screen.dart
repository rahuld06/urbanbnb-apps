import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import '../trips/trip_screen.dart';

/// Confirm and pay. Creates the booking, opens Razorpay, then verifies the
/// payment with the server. Money is only authorised here; it is captured
/// into escrow when the host accepts.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({
    super.key,
    required this.listing,
    required this.dates,
    required this.adults,
    this.unitId,
    this.children = 0,
    this.infants = 0,
    this.pets = 0,
    this.unpaid,
  });
  final Listing listing;
  final DateTimeRange dates;
  final int? unitId;

  /// An existing booking still waiting for payment: pay for it instead of
  /// creating a new one (its dates are already held).
  final Booking? unpaid;
  final int adults;
  final int children;
  final int infants;
  final int pets;

  int get totalGuests => adults + children;

  String get guestSummary {
    final parts = <String>[];
    parts.add(plural(totalGuests, 'guest'));
    if (infants > 0) parts.add(plural(infants, 'infant'));
    if (pets > 0) parts.add(plural(pets, 'pet'));
    return parts.join(', ');
  }

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _razorpay = Razorpay();
  Quote? _quote;
  Object? _error;
  Booking? _booking;
  bool _paying = false;

  ApiClient get _api => context.read<Session>().api;

  @override
  void initState() {
    super.initState();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, (_) {});
    final unpaid = widget.unpaid;
    if (unpaid != null) {
      // Already priced, and it holds its own nights (a fresh quote would call
      // them taken). Show what it will charge.
      _booking = unpaid;
      _quote = Quote({...unpaid.raw, 'available': true});
    } else {
      _loadQuote();
    }
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _loadQuote() async {
    try {
      final res = await _api.get('/listings/${widget.listing.id}/quote',
          query: {
            'check_in': ymd(widget.dates.start),
            'check_out': ymd(widget.dates.end),
            'guests': '${widget.totalGuests}',
            if (widget.unitId != null) 'unit_id': '${widget.unitId}',
          });
      setState(() => _quote = Quote((res as Map).cast<String, dynamic>()));
    } catch (e) {
      setState(() => _error = e);
    }
  }

  Future<void> _pay() async {
    setState(() => _paying = true);
    try {
      // A retry pays for the booking already made (same order, same held
      // dates). Creating a second one would clash with the first's hold.
      final existing = _booking;
      final res = (await (existing != null
              ? _api.post('/customer/bookings/${existing.reference}/payment')
              : _api.post('/customer/bookings', {
                  'listing_id': widget.listing.id,
                  'check_in': ymd(widget.dates.start),
                  'check_out': ymd(widget.dates.end),
                  'guests': widget.totalGuests,
                  'adults': widget.adults,
                  if (widget.unitId != null) 'unit_id': widget.unitId,
                  if (widget.children > 0) 'children': widget.children,
                  if (widget.infants > 0) 'infants': widget.infants,
                  if (widget.pets > 0) 'pets': widget.pets,
                })) as Map)
          .cast<String, dynamic>();

      final bookingJson = (res['booking'] as Map).cast<String, dynamic>();
      _booking = Booking(((bookingJson['data'] ?? bookingJson) as Map)
          .cast<String, dynamic>());
      final p = (res['payment'] as Map).cast<String, dynamic>();
      final account = context.read<Session>().account;

      _razorpay.open({
        'key': p['key_id'],
        'order_id': p['order_id'],
        'amount': p['amount'],
        'currency': p['currency'] ?? 'INR',
        'name': p['name'] ?? 'UrbanBnB',
        'description': p['description'] ?? 'Booking ${_booking!.reference}',
        'prefill': {
          ...?(p['prefill'] as Map?)?.cast<String, dynamic>(),
          if (account != null && !account.needsEmail) 'email': account.email,
          if (account?.phone != null) 'contact': account!.phone,
        },
        'theme': {'color': '#16C047'},
        'retry': {'enabled': true, 'max_count': 2},
      });
    } catch (e) {
      setState(() => _paying = false);
      if (!mounted) return;
      // First booking: the guest adds an ID, then the booking goes through.
      if (e is ApiException && e.code == 'KYC_REQUIRED') {
        final done = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const KycScreen()));
        if (done == true && mounted) await _pay();
        return;
      }
      showSnack(context, errorText(e), error: true);
    }
  }

  Future<void> _onSuccess(PaymentSuccessResponse r) async {
    final b = _booking;
    if (b == null) return;
    var verified = false;
    try {
      final res =
          (await _api.post('/customer/bookings/${b.reference}/payment/verify', {
        'razorpay_payment_id': r.paymentId,
        'razorpay_order_id': r.orderId,
        'razorpay_signature': r.signature,
      }) as Map)
              .cast<String, dynamic>();
      final bj = (res['booking'] as Map).cast<String, dynamic>();
      _booking = Booking(((bj['data'] ?? bj) as Map).cast<String, dynamic>());
      verified = _booking!.isPaid;
    } catch (_) {
      // The webhook confirms the payment too; the trip screen will catch up.
    }
    if (!mounted) return;
    setState(() => _paying = false);
    final view = await _showPaymentResult(verified, r.paymentId);
    if (!mounted) return;
    Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => view == true
                ? TripScreen(reference: b.reference)
                : BookingDoneScreen(reference: b.reference)));
  }

  /// Shown right after Razorpay reports success: the details once our server has
  /// verified the payment, or a plain "confirming" note if it could not yet.
  /// True when the guest asks to see the booking.
  Future<bool?> _showPaymentResult(bool verified, String? paymentId) {
    final b = _booking!;
    final still = MediaQuery.disableAnimationsOf(context);
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        icon: verified
            ? const Icon(Icons.check_circle_rounded, color: Brand.greenDeep, size: 44)
                .animate(value: still ? 1 : 0, autoPlay: !still)
                .fadeIn(duration: 150.ms)
                .scaleXY(begin: 0.5, end: 1, duration: 300.ms, curve: Curves.easeOutBack)
            : const Icon(Icons.hourglass_top_rounded, color: Brand.muted, size: 44),
        title: Text(verified ? 'Payment successful' : 'Confirming your payment'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!verified)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text('Razorpay says the payment went through. We are confirming it now; '
                  'your trip updates within a few minutes. Do not pay again.'),
            ),
          InfoRow('Booking ID', b.reference),
          InfoRow('Payment ID', paymentId ?? '—'),
          InfoRow(verified ? 'Amount paid' : 'Amount', money(b.totalMinor)),
          InfoRow('Stay', widget.listing.title),
          InfoRow('Dates', '${weekdayDate(widget.dates.start)} – ${weekdayDate(widget.dates.end)}'),
        ]),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('View booking'),
          ),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close')),
        ],
      ),
    );
  }

  void _onError(PaymentFailureResponse r) {
    setState(() => _paying = false);
    final cancelled = r.code == Razorpay.PAYMENT_CANCELLED;
    showSnack(
        context,
        cancelled
            ? 'Payment cancelled. Your dates are held for a few minutes if you want to try again.'
            : (r.message ?? 'Payment failed.'),
        error: !cancelled);
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.listing;
    final q = _quote;
    return Scaffold(
      appBar: AppBar(
          title: Text(l.instantBook ? 'Confirm and pay' : 'Request to book')),
      body: _error != null
          ? ErrorRetry(message: errorText(_error!), onRetry: _loadQuote)
          : q == null
              ? const SkeletonList(children: [
                  Row(children: [
                    SkeletonBox(width: 96, height: 76),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonText(width: 190),
                            SkeletonText(width: 120),
                          ]),
                    ),
                  ]),
                  Divider(height: 32),
                  SkeletonText(width: 90, size: 18),
                  SizedBox(height: 8),
                  SkeletonRepeat(2, SkeletonInfoRow()),
                  Divider(height: 32),
                  SkeletonText(width: 120, size: 18),
                  SizedBox(height: 8),
                  SkeletonRepeat(4, SkeletonInfoRow()),
                  Divider(),
                  SkeletonInfoRow(),
                  SizedBox(height: 16),
                  SkeletonBox(height: 88, radius: 14),
                  SizedBox(height: 24),
                  SkeletonBox.button(),
                ])
              : ListView(padding: const EdgeInsets.all(16), children: [
                  Row(children: [
                    SizedBox(
                        width: 96, height: 76, child: NetPhoto(l.coverUrl)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800)),
                            Text(l.area,
                                style: const TextStyle(color: Brand.muted)),
                            if (l.ratingCount > 0)
                              Row(children: [
                                const Icon(Icons.star_rounded,
                                    size: 16, color: Brand.gold),
                                Text(
                                    ' ${l.ratingAvg.toStringAsFixed(2)} (${l.ratingCount})'),
                              ]),
                          ]),
                    ),
                  ]),
                  const Divider(height: 32),
                  const Text('Your trip',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                  const SizedBox(height: 8),
                  InfoRow(
                      'Dates', dateRange(widget.dates.start, widget.dates.end)),
                  InfoRow('Guests', widget.guestSummary),
                  const Divider(height: 32),
                  const Text('Price details',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                  const SizedBox(height: 8),
                  InfoRow(
                      '${money(q.nightlyRateMinor)} × ${plural(q.nights, 'night')}',
                      money(q.subtotalMinor)),
                  if (q.extraGuestFeeMinor > 0)
                    InfoRow('Extra guests', money(q.extraGuestFeeMinor)),
                  if (q.cleaningFeeMinor > 0)
                    InfoRow('Cleaning fee', money(q.cleaningFeeMinor)),
                  InfoRow('UrbanBnB service fee', money(q.serviceFeeMinor)),
                  if (q.feeGstMinor > 0)
                    InfoRow('GST on service fee', money(q.feeGstMinor)),
                  if (q.roomGstMinor > 0)
                    InfoRow('GST on stay (${percentFromBps(q.roomGstRateBps)}%)',
                        money(q.roomGstMinor)),
                  if (q.securityDepositMinor > 0)
                    InfoRow('Refundable security deposit',
                        money(q.securityDepositMinor)),
                  const Divider(),
                  InfoRow('Total (INR)', money(q.totalMinor), bold: true),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: Brand.wash,
                        borderRadius: BorderRadius.circular(14)),
                    child: Text(
                      l.instantBook
                          ? 'Your payment is held by UrbanBnB, not the host, and released to them ${context.watch<Session>().payoutTiming}.'
                          : 'You will not be charged yet. We hold the amount on your card or UPI while ${l.hostName} '
                              'reviews your request (within ${context.watch<Session>().hostResponseHours} hours). If they decline, the hold is released.',
                      style: const TextStyle(color: Brand.forest),
                    ),
                  ),
                  if (!q.available)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Text('These dates are no longer available.',
                          style: TextStyle(color: Brand.danger)),
                    ),
                  const SizedBox(height: 24),
                  BusyButton(
                    label: _paying
                        ? 'Opening payment…'
                        : 'Pay ${money(q.totalMinor)}',
                    icon: Icons.lock_outline_rounded,
                    onPressed: (_paying || !q.available) ? null : _pay,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                      'Payments are processed securely by Razorpay. Cards, UPI and net banking accepted.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Brand.muted, fontSize: 12)),
                ]),
    );
  }
}

class BookingDoneScreen extends StatelessWidget {
  const BookingDoneScreen({super.key, required this.reference});
  final String reference;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(automaticallyImplyLeading: false),
        body: EmptyState(
          icon: Icons.celebration_outlined,
          title: 'Booking sent',
          message:
              'Reference $reference. We will let you know as soon as your host responds. '
              'You can message them from your trip.',
          action: Column(children: [
            FilledButton(
              onPressed: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                      builder: (_) => TripScreen(reference: reference))),
              child: const Text('View trip'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Text('Back to exploring'),
            ),
          ]),
        ),
      );
}
