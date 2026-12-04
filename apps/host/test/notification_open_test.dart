import 'package:flutter_test/flutter_test.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:urbanbnb_host/shell.dart';

/// Every address the server puts on a host notification opens a real tab.
void main() {
  test('booking alerts open Bookings', () {
    for (final path in ['/host/requests', '/host/guest-reviews']) {
      expect(hostTabFor(path), 1, reason: path);
    }
  });

  test('listings, documents, payouts and the dashboard', () {
    expect(hostTabFor(notificationPath('https://urbanbnb.in/host/listings/create')), 2);
    expect(hostTabFor('/host/listings'), 2);
    expect(hostTabFor('/host/verification'), 4);
    expect(hostTabFor('/host'), 0);
    expect(hostTabFor('/messages'), 3);
  });
}
