import 'package:flutter_test/flutter_test.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

void main() {
  test('GST rates read as plain percentages', () {
    expect(percentFromBps(500), '5');
    expect(percentFromBps(1800), '18');
    expect(percentFromBps(1250), '12.5');
    expect(percentFromBps(10000), '100');
    expect(percentFromBps(0), '0');
  });

  test('a quote carries the GST lines the server sends', () {
    final q = Quote({
      'total_minor': 221800, 'subtotal_minor': 200000, 'service_fee_minor': 10000,
      'fee_gst_minor': 1800, 'room_gst_minor': 10000, 'room_gst_rate_bps': 500,
      'security_deposit_minor': 0, 'extra_guest_fee_minor': 0,
    });
    expect(q.feeGstMinor + q.roomGstMinor, 11800);
    expect(q.subtotalMinor + q.serviceFeeMinor + q.feeGstMinor + q.roomGstMinor, q.totalMinor);
    expect(percentFromBps(q.roomGstRateBps), '5');
  });

  test('an older server without GST fields shows no GST', () {
    final q = Quote({'total_minor': 105000, 'subtotal_minor': 100000, 'service_fee_minor': 5000});
    expect(q.feeGstMinor, 0);
    expect(q.roomGstMinor, 0);
  });
}
