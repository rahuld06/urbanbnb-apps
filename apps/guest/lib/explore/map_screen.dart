import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import 'filters_sheet.dart';
import 'listing_screen.dart';
import 'search_query.dart';

/// A pin from GET /listings/map. Coordinates are rounded to about 1 km by the
/// server, as on the website, so pins show the area, never the exact address.
class MapPin {
  MapPin(Map<String, dynamic> j)
      : id = '${j['id']}',
        title = '${j['title'] ?? ''}',
        area = '${j['area'] ?? ''}',
        lat = (j['lat'] as num).toDouble(),
        lng = (j['lng'] as num).toDouble(),
        priceMinor = (j['nightly_price_minor'] as num?)?.toInt() ?? 0,
        ratingAvg = (j['rating_avg'] as num?)?.toDouble() ?? 0,
        ratingCount = (j['rating_count'] as num?)?.toInt() ?? 0,
        photo = j['photo'] as String?;

  final String id;
  final String title;
  final String area;
  final double lat;
  final double lng;
  final int priceMinor;
  final double ratingAvg;
  final int ratingCount;
  final String? photo;
}

/// Map search, open to everyone (no sign-in), like the website's "Show map".
/// Moving the map searches the area on screen with the same filters as the list.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.query});
  final SearchQuery query;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

/// Google Maps when the app is built with a Maps key (--dart-define=GOOGLE_MAPS=true,
/// set by CI when the GOOGLE_MAPS_ANDROID_KEY secret exists); OpenStreetMap otherwise.
const bool useGoogleMaps = bool.fromEnvironment('GOOGLE_MAPS');

class _MapScreenState extends State<MapScreen> {
  // North-east India, the website's starting view.
  static const _start = LatLng(25.5, 91.9);

  final _map = MapController();
  gm.GoogleMapController? _gmap;
  final Map<String, gm.BitmapDescriptor> _icons =
      {}; // price tag images, by label and state
  Timer? _debounce;
  List<MapPin> _pins = const [];
  MapPin? _selected;
  bool _loading = false;
  String? _error;
  int _request = 0;
  bool _changed = false; // filters changed here, so the list should refresh too

  @override
  void dispose() {
    _debounce?.cancel();
    _map.dispose();
    _gmap?.dispose();
    super.dispose();
  }

  /// south, west, north, east of the area on screen.
  Future<List<double>?> _visibleBounds() async {
    if (useGoogleMaps) {
      final r = await _gmap?.getVisibleRegion();
      if (r == null) return null;
      return [
        r.southwest.latitude,
        r.southwest.longitude,
        r.northeast.latitude,
        r.northeast.longitude
      ];
    }
    final b = _map.camera.visibleBounds;
    return [b.south, b.west, b.north, b.east];
  }

  /// A white (or dark when selected) rounded price tag, drawn once per label.
  Future<gm.BitmapDescriptor> _priceIcon(String label, bool selected) async {
    final key = '$label|$selected';
    final cached = _icons[key];
    if (cached != null) return cached;

    final dpr = ui.PlatformDispatcher.instance.views.first.devicePixelRatio;
    final text = TextPainter(
      text: TextSpan(
          text: label,
          style: TextStyle(
              fontSize: 12 * dpr,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : Brand.ink)),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = text.width + 20 * dpr, h = text.height + 12 * dpr;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, w, h), Radius.circular(h / 2));
    canvas.drawRRect(
        rect.shift(Offset(0, 1.5 * dpr)), Paint()..color = Colors.black26);
    canvas.drawRRect(
        rect, Paint()..color = selected ? Brand.ink : Colors.white);
    text.paint(canvas, Offset(10 * dpr, 6 * dpr));
    final image =
        await recorder.endRecording().toImage(w.ceil(), (h + 2 * dpr).ceil());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final icon = gm.BitmapDescriptor.bytes(bytes!.buffer.asUint8List(),
        imagePixelRatio: dpr);
    return _icons[key] = icon;
  }

  Future<void> _prepareIcons(List<MapPin> pins) async {
    if (!useGoogleMaps) return;
    for (final p in pins) {
      await _priceIcon(money(p.priceMinor), false);
      await _priceIcon(money(p.priceMinor), true);
    }
  }

  Set<gm.Marker> get _googleMarkers => {
        for (final p in _pins)
          gm.Marker(
            markerId: gm.MarkerId(p.id),
            position: gm.LatLng(p.lat, p.lng),
            icon: _icons['${money(p.priceMinor)}|${_selected?.id == p.id}'] ??
                gm.BitmapDescriptor.defaultMarker,
            anchor: const Offset(0.5, 0.5),
            zIndexInt: _selected?.id == p.id ? 2 : 1,
            onTap: () => setState(() => _selected = p),
          ),
      };

  void _scheduleLoad() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _load);
  }

  Future<void> _load() async {
    final b = await _visibleBounds();
    if (b == null || !mounted) return;
    final bounds = b.map((n) => n.toStringAsFixed(5)).join(',');
    final id = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await context.read<Session>().api.get('/listings/map',
              query: {...widget.query.toQuery(forMap: true), 'bounds': bounds})
          as Map;
      if (!mounted || id != _request) return; // a newer search has started
      final pins = (res['pins'] as List? ?? [])
          .map((e) => MapPin((e as Map).cast<String, dynamic>()))
          .toList();
      await _prepareIcons(pins);
      if (!mounted || id != _request) return;
      setState(() {
        _pins = pins;
        if (_selected != null && !pins.any((p) => p.id == _selected!.id)) {
          _selected = null;
        }
      });
    } catch (e) {
      if (!mounted || id != _request) return;
      // A very zoomed-out view is refused by the server (too large an area).
      setState(() => _error = e is ApiException && e.status == 422
          ? 'Zoom in a little to search this area.'
          : errorText(e));
    } finally {
      if (mounted && id == _request) setState(() => _loading = false);
    }
  }

  Future<void> _filters() async {
    if (await showFiltersSheet(context, widget.query, showSort: false)) {
      _changed = true;
      _load();
    }
  }

  void _openStay(MapPin pin) {
    final q = widget.query;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ListingScreen(
          listingId: pin.id,
          dates: q.dates,
          adults: q.adults,
          children: q.children,
          infants: q.infants,
          pets: q.pets,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.query.summary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15)),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FiltersButton(
                  count: widget.query.activeFilters, onPressed: _filters),
            ),
          ],
        ),
        body: Stack(children: [
          if (useGoogleMaps)
            gm.GoogleMap(
              initialCameraPosition: const gm.CameraPosition(
                  target: gm.LatLng(25.5, 91.9), zoom: 7),
              onMapCreated: (c) {
                _gmap = c;
                _load();
              },
              onCameraIdle: _scheduleLoad,
              onTap: (_) => setState(() => _selected = null),
              markers: _googleMarkers,
              rotateGesturesEnabled: false,
              tiltGesturesEnabled: false,
              mapToolbarEnabled: false,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              minMaxZoomPreference: const gm.MinMaxZoomPreference(4, 18),
            )
          else
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: _start,
                initialZoom: 7,
                minZoom: 4,
                maxZoom: 18,
                interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                onMapReady: _load,
                onPositionChanged: (_, hasGesture) {
                  if (hasGesture) _scheduleLoad();
                },
                onTap: (_, __) => setState(() => _selected = null),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'in.urbanbnb.guest',
                  maxZoom: 18,
                ),
                MarkerLayer(markers: [
                  for (final p in _pins)
                    Marker(
                      point: LatLng(p.lat, p.lng),
                      width: 92,
                      height: 34,
                      child: _PricePin(
                        pin: p,
                        selected: _selected?.id == p.id,
                        onTap: () => setState(() => _selected = p),
                      ),
                    ),
                ]),
                const RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution('OpenStreetMap contributors')
                  ],
                ),
              ],
            ),
          Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: Center(
              child: Material(
                elevation: 2,
                borderRadius: BorderRadius.circular(999),
                color: Theme.of(context).cardTheme.color ?? Colors.white,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (_loading) ...[
                      const SizedBox.square(
                          dimension: 14,
                          child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      _error ??
                          (_loading
                              ? 'Searching this area…'
                              : '${plural(_pins.length, 'stay')} in this area'),
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: _error != null ? Brand.danger : null),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          if (_selected != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 16,
              child: SafeArea(
                  top: false,
                  child: _PinCard(
                      pin: _selected!, onTap: () => _openStay(_selected!))),
            ),
        ]),
      ),
    );
  }
}

class _PricePin extends StatelessWidget {
  const _PricePin(
      {required this.pin, required this.selected, required this.onTap});
  final MapPin pin;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Center(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: selected ? Brand.ink : Colors.white,
              borderRadius: BorderRadius.circular(999),
              boxShadow: const [
                BoxShadow(
                    color: Colors.black26, blurRadius: 4, offset: Offset(0, 1))
              ],
            ),
            child: Text(
              money(pin.priceMinor),
              maxLines: 1,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: selected ? Colors.white : Brand.ink),
            ),
          ),
        ),
      );
}

class _PinCard extends StatelessWidget {
  const _PinCard({required this.pin, required this.onTap});
  final MapPin pin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        elevation: 6,
        borderRadius: BorderRadius.circular(16),
        color: Theme.of(context).cardTheme.color ?? Colors.white,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              NetPhoto(pin.photo, width: 96, height: 80, radius: 12),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(pin.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      if (pin.area.isNotEmpty)
                        Text(pin.area,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Brand.muted)),
                      const SizedBox(height: 4),
                      Row(children: [
                        Text.rich(TextSpan(children: [
                          TextSpan(
                              text: money(pin.priceMinor),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                          const TextSpan(text: ' night'),
                        ])),
                        const Spacer(),
                        if (pin.ratingCount > 0) ...[
                          const Icon(Icons.star_rounded,
                              size: 16, color: Brand.gold),
                          Text(' ${pin.ratingAvg.toStringAsFixed(2)}'),
                        ] else
                          const Text('New'),
                      ]),
                    ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: Brand.muted),
            ]),
          ),
        ),
      );
}
