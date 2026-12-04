import 'package:flutter_test/flutter_test.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:urbanbnb_guest/shell.dart';

/// Every address the server puts on a guest notification opens a real tab.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the address on a notification is reduced to its path', () {
    expect(notificationPath('https://urbanbnb.in/trips'), '/trips');
    expect(notificationPath('https://urbanbnb.in/trips/?x=1'), '/trips');
    expect(notificationPath('https://urbanbnb.in/'), '/');
    expect(notificationPath(null), '');
  });

  test('booking, invoice and review alerts open Trips', () {
    for (final url in ['https://urbanbnb.in/trips', 'https://urbanbnb.in/documents/UB%2F2026-27%2F000001',
      'https://urbanbnb.in/reviews/UB-ABC123']) {
      expect(guestTabFor(notificationPath(url)), 2, reason: url);
    }
  });

  test('other guest addresses', () {
    expect(guestTabFor('/messages'), 3);
    expect(guestTabFor('/notifications'), 4);
    expect(guestTabFor('/'), 0);
    expect(guestTabFor('/host/requests'), isNull);   // a host link in the guest app stays put
  });

  test('a tapped notification for a tab is handed to the shell', () {
    openFromNotification('booking_update', 'https://urbanbnb.in/trips');
    expect(pushRoute.value, '/trips');
    pushRoute.value = null;
    openFromNotification('new_message', 'https://urbanbnb.in/messages/42');
    expect(pushRoute.value, isNull);   // chats open the conversation instead
  });
}
