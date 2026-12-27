import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';
import 'package:urbanbnb_host/bookings/bookings_screens.dart';

class BookingApi extends ApiClient {
  BookingApi(this.guest);
  final Map<String, dynamic>? guest;

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async => {
        'data': {
          'reference': 'BK-1',
          'status': 'confirmed',
          'check_in': '2027-01-10',
          'check_out': '2027-01-12',
          'nights': 2,
          'guests': 2,
          'listing': {'id': 'a', 'title': 'Pine View'},
          'guest': guest,
        }
      };
}

void main() {
  for (final (guest, initial, name) in [
    (null, '?', 'Guest'),
    (<String, dynamic>{'name': null}, '?', 'Guest'),
    (<String, dynamic>{'name': 'asha'}, 'A', 'asha'),
  ]) {
    testWidgets('a booking opens when the guest is $guest', (tester) async {
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: Session(appName: 'test', hostApp: true, api: BookingApi(guest)..token = 't')..account = Account({'id': 1}),
        child: const MaterialApp(home: HostBookingScreen(reference: 'BK-1')),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      expect(find.text(initial), findsOneWidget);
      expect(find.text(name), findsOneWidget);
    });
  }
}
