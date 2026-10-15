import 'package:flutter_test/flutter_test.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

void main() {
  test('listing status labels', () {
    expect(listingStatusLabel('approved'), 'Live');
    expect(listingStatusLabel('pending_approval'), 'In review');
  });
}
