import 'package:intl/intl.dart';

final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _inrPaise = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);

/// ₹ from minor units (paise). Whole rupees unless there are paise.
String money(int minor) => (minor % 100 == 0) ? _inr.format(minor / 100) : _inrPaise.format(minor / 100);

/// Rupees typed by a person → paise for the API.
int toMinor(String rupees) {
  final cleaned = rupees.replaceAll(RegExp(r'[^0-9.]'), '');
  return ((double.tryParse(cleaned) ?? 0) * 100).round();
}

String fromMinor(int? minor) {
  if (minor == null) return '';
  final r = minor / 100;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(2);
}

String ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String dayMonth(DateTime d) => DateFormat('d MMM').format(d);
String dayMonthYear(DateTime d) => DateFormat('d MMM yyyy').format(d);
String weekdayDate(DateTime d) => DateFormat('EEE, d MMM').format(d);
String dateTime(DateTime d) => DateFormat('d MMM, h:mm a').format(d);

String dateRange(DateTime a, DateTime b) =>
    a.year == b.year ? '${dayMonth(a)} – ${dayMonthYear(b)}' : '${dayMonthYear(a)} – ${dayMonthYear(b)}';

/// "2 h ago", "yesterday", "3 Oct".
String relative(DateTime? d) {
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  if (diff.inDays == 1) return 'yesterday';
  if (diff.inDays < 7) return '${diff.inDays} days ago';
  return dayMonth(d);
}

String plural(int n, String one, [String? many]) => '$n ${n == 1 ? one : (many ?? '${one}s')}';

/// Human words for booking and escrow states.
String bookingStatusLabel(String s) => switch (s) {
      'pending_payment' => 'Waiting for payment',
      'requested' => 'Waiting for host',
      'confirmed' => 'Confirmed',
      'checked_in' => 'Checked in',
      'completed' => 'Completed',
      'declined' => 'Declined',
      'expired' => 'Expired',
      'cancelled' => 'Cancelled',
      _ => s.replaceAll('_', ' '),
    };

String escrowStatusLabel(String s) => switch (s) {
      'awaiting_payment' => 'Awaiting payment',
      'authorized' => 'Payment authorised',
      'held_in_escrow' => 'Held safely',
      'disputed' => 'On hold (dispute)',
      'payout_processing' => 'Payout on its way',
      'released_to_host' => 'Paid to host',
      'refunded_to_customer' => 'Refunded',
      'voided' => 'Released, not charged',
      'failed' => 'Failed',
      _ => s.replaceAll('_', ' '),
    };

String listingStatusLabel(String? s) => switch (s) {
      'draft' => 'Draft',
      'pending_approval' => 'In review',
      'approved' => 'Live',
      'rejected' => 'Changes needed',
      'suspended' => 'Paused by UrbanBnB',
      'archived' => 'Archived',
      _ => s ?? '',
    };

/// 500 → "5", 1250 → "12.5" (basis points as a percentage, no trailing zeros).
String percentFromBps(int bps) {
  final s = (bps / 100).toStringAsFixed(2);
  return s.replaceFirst(RegExp(r'\.?0+$'), '');
}
