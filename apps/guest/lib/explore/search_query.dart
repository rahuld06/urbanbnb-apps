import 'package:flutter/material.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

/// The search a guest is running: the search bar (where, when, who) plus the
/// filter panel. Mirrors the website's home page so the same parameters give
/// the same results on GET /listings and GET /listings/map. Signing in is
/// never needed to search, filter or use the map.
class SearchQuery {
  // Search bar
  String? text; // free text: place, area or stay name ("q")
  String? city;
  String? category;
  DateTimeRange? dates;
  int adults = 0;
  int children = 0;
  int infants = 0;
  int pets = 0;

  // Filter panel (prices in rupees, as on the website)
  int? priceMin;
  int? priceMax;
  int? bedrooms;
  int? beds;
  int? bathrooms;
  Set<String> amenities = {};
  bool instantBook = false;
  bool topRated = false; // 4.5 and up
  String sort = 'recommended';

  int get totalGuests => adults + children;

  /// Filters the map endpoint also understands (everything except sort).
  Map<String, dynamic> toQuery({bool forMap = false}) => {
        if (text != null && text!.trim().isNotEmpty) 'q': text!.trim(),
        'city': city,
        'category': category,
        // The API adds adults and children together, like the website.
        if (adults > 0) 'adults': adults,
        if (children > 0) 'children': children,
        if (infants > 0) 'infants': infants,
        if (pets > 0) 'pets': pets,
        if (dates != null) 'check_in': ymd(dates!.start),
        if (dates != null) 'check_out': ymd(dates!.end),
        'price_min': priceMin,
        'price_max': priceMax,
        'bedrooms': bedrooms,
        'beds': beds,
        'bathrooms': bathrooms,
        if (amenities.isNotEmpty) 'amenities': amenities.join(','),
        if (instantBook) 'instant_book': 1,
        if (topRated) 'rating_min': 4.5,
        if (!forMap && sort != 'recommended') 'sort': sort,
      };

  /// How many filter-panel settings are on, for the badge on the filter button.
  int get activeFilters => [
        priceMin != null || priceMax != null,
        bedrooms != null,
        beds != null,
        bathrooms != null,
        amenities.isNotEmpty,
        instantBook,
        topRated,
        sort != 'recommended',
      ].where((on) => on).length;

  void clearFilters() {
    priceMin = null;
    priceMax = null;
    bedrooms = null;
    beds = null;
    bathrooms = null;
    amenities = {};
    instantBook = false;
    topRated = false;
    sort = 'recommended';
  }

  void clearAll() {
    text = null;
    city = null;
    category = null;
    dates = null;
    adults = 0;
    children = 0;
    infants = 0;
    pets = 0;
    clearFilters();
  }

  String get _guestSummary {
    if (adults == 0 && children == 0 && infants == 0 && pets == 0) {
      return 'Add guests';
    }
    final parts = <String>[];
    final people = adults + children;
    if (people > 0) parts.add(plural(people, 'guest'));
    if (infants > 0) parts.add(plural(infants, 'infant'));
    if (pets > 0) parts.add(plural(pets, 'pet'));
    return parts.join(', ');
  }

  String get summary {
    final where = (text != null && text!.trim().isNotEmpty)
        ? '"${text!.trim()}"'
        : (city ?? 'Anywhere');
    final parts = [
      where,
      dates != null ? dateRange(dates!.start, dates!.end) : 'Any week',
      _guestSummary,
    ];
    return parts.join(' · ');
  }
}
