import 'package:flutter_test/flutter_test.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

void main() {
  test('a listing exposes its bookable rooms', () {
    final l = Listing({
      'units': [
        {'id': 7, 'name': 'Room A', 'max_guests': 2, 'nightly_price_minor': 250000},
        {'id': 8, 'name': 'Room B', 'max_guests': 3, 'nightly_price_minor': 300000},
      ],
    });
    expect(l.units.map((u) => u.id), [7, 8]);
    expect(l.units.last.maxGuests, 3);
    expect(Listing({}).units, isEmpty);
  });

  test('an unpaid booking carries its room and prices as a quote', () {
    final b = Booking({
      'reference': 'UB-TEST', 'unit_id': 7, 'nights': 2, 'nightly_rate_minor': 250000,
      'subtotal_minor': 500000, 'service_fee_minor': 25000, 'total_minor': 525000,
    });
    expect(b.unitId, 7);
    final q = Quote({...b.raw, 'available': true});
    expect(q.available, isTrue);
    expect(q.totalMinor, 525000);
    expect(q.serviceFeeMinor, 25000);
  });
}
