import 'package:flutter_test/flutter_test.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

void main() {
  test('money formats paise as rupees', () {
    expect(money(480000), '₹4,800');
    expect(toMinor('4,800'), 480000);
  });

  test('booking parses API fields', () {
    final b = Booking({'reference': 'BK-1', 'status': 'confirmed', 'check_in': '2026-11-01', 'check_out': '2026-11-03', 'nights': 2});
    expect(b.nights, 2);
    expect(b.isUpcoming, isTrue);
  });
}
