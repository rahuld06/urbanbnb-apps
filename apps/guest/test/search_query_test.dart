import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urbanbnb_guest/explore/search_query.dart';

void main() {
  test('an empty search sends nothing that would narrow the results', () {
    final q = SearchQuery().toQuery();
    q.removeWhere((_, v) => v == null);
    expect(q, isEmpty);
  });

  test('search bar and filter panel use the website parameter names', () {
    final q = SearchQuery()
      ..text = '  Laitumkhrah '
      ..city = 'Shillong'
      ..category = 'homestay'
      ..dates = DateTimeRange(start: DateTime(2026, 12, 20), end: DateTime(2026, 12, 23))
      ..adults = 2
      ..children = 1
      ..pets = 1
      ..priceMin = 1500
      ..priceMax = 6000
      ..bedrooms = 2
      ..beds = 3
      ..bathrooms = 1
      ..amenities = {'wifi', 'parking'}
      ..instantBook = true
      ..topRated = true
      ..sort = 'price_low';

    final list = q.toQuery();
    expect(list['q'], 'Laitumkhrah');
    expect(list['city'], 'Shillong');
    expect(list['category'], 'homestay');
    expect(list['check_in'], '2026-12-20');
    expect(list['check_out'], '2026-12-23');
    // The API adds adults and children up; the old build sent these but the API ignored them.
    expect(list['adults'], 2);
    expect(list['children'], 1);
    expect(list['pets'], 1);
    expect(list['price_min'], 1500);
    expect(list['price_max'], 6000);
    expect(list['bedrooms'], 2);
    expect(list['beds'], 3);
    expect(list['bathrooms'], 1);
    expect((list['amenities'] as String).split(',').toSet(), {'wifi', 'parking'});
    expect(list['instant_book'], 1);
    expect(list['rating_min'], 4.5);
    expect(list['sort'], 'price_low');
    expect(q.activeFilters, 8); // price, bedrooms, beds, bathrooms, amenities, instant, rating, sort

    // The map takes the same filters but has no sort order.
    expect(q.toQuery(forMap: true).containsKey('sort'), isFalse);
  });

  test('clearing filters keeps the search bar, clearing all resets everything', () {
    final q = SearchQuery()
      ..city = 'Guwahati'
      ..bedrooms = 2
      ..amenities = {'wifi'};
    q.clearFilters();
    expect(q.city, 'Guwahati');
    expect(q.activeFilters, 0);
    q.clearAll();
    expect(q.city, isNull);
    expect(q.summary, 'Anywhere · Any week · Add guests');
  });
}
