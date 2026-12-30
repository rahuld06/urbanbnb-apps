import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import 'filters_sheet.dart';
import 'heart_button.dart';
import 'listing_screen.dart';
import 'map_screen.dart';
import 'search_query.dart';

export 'search_query.dart' show SearchQuery;

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _q = SearchQuery();
  final _items = <Listing>[];
  final _scroll = ScrollController();
  String? _cursor;
  bool _loading = false;
  bool _hasMore = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 600) {
        _more();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() {
      _items.clear();
      _cursor = null;
      _hasMore = true;
      _error = null;
    });
    await _more();
  }

  Future<void> _more() async {
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);
    try {
      final api = context.read<Session>().api;
      final res = await api.get('/listings',
          query: {..._q.toQuery(), if (_cursor != null) 'cursor': _cursor});
      final page = PageResult.parse(res, Listing.new);
      setState(() {
        _items.addAll(page.items);
        _cursor = page.nextCursor;
        _hasMore = page.nextCursor != null;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openSearch() async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _SearchSheet(query: _q),
    );
    if (changed == true) _refresh();
  }

  Future<void> _openFilters() async {
    if (await showFiltersSheet(context, _q)) _refresh();
  }

  /// Map search, open to signed-out guests as on the website.
  Future<void> _openMap() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => MapScreen(query: _q)),
    );
    if (changed == true) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final meta = context.watch<Session>().meta;
    final categories = meta?.categories ?? const <Option>[];
    final still = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'explore-map',
        onPressed: _openMap,
        backgroundColor: Brand.ink,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.map_outlined),
        label: const Text('Map'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(controller: _scroll, slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(children: [
                  Expanded(
                    child: Material(
                      elevation: 3,
                      shadowColor: Colors.black26,
                      borderRadius: BorderRadius.circular(999),
                      color: Theme.of(context).cardTheme.color,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: _openSearch,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 10, 18, 10),
                          child: Row(children: [
                            const CircleAvatar(
                              backgroundColor: Brand.green,
                              child: Icon(Icons.search_rounded,
                                  color: Brand.onGreen),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Where to?',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w800)),
                                    Text(_q.summary,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            color: Brand.muted, fontSize: 13)),
                                  ]),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FiltersButton(
                      count: _q.activeFilters, onPressed: _openFilters),
                ]),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final c in [Option('', 'All stays'), ...categories])
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ChoiceChip(
                          label: Text(c.label),
                          selected: (_q.category ?? '') == c.value,
                          onSelected: (_) {
                            _q.category = c.value.isEmpty ? null : c.value;
                            _refresh();
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_items.isEmpty && _loading)
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 96),
                sliver: SliverToBoxAdapter(
                  child: Skeleton(
                    child: Column(children: [
                      ListingCardSkeleton(),
                      SizedBox(height: 20),
                      ListingCardSkeleton(),
                      SizedBox(height: 20),
                      ListingCardSkeleton(),
                    ]),
                  ),
                ),
              )
            else if (_items.isEmpty && _error != null)
              SliverFillRemaining(
                  child: ErrorRetry(
                      message: errorText(_error!), onRetry: _refresh))
            else if (_items.isEmpty)
              SliverFillRemaining(
                child: EmptyState(
                  icon: Icons.travel_explore_rounded,
                  title: 'No stays match your search',
                  message:
                      'Try different dates, fewer guests, or clear the filters.',
                  action: OutlinedButton(
                    onPressed: () {
                      _q.clearAll();
                      _refresh();
                    },
                    child: const Text('Show all stays'),
                  ),
                ),
              )
            else
              SliverPadding(
                // Bottom room so the Map button never covers the last card.
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                sliver: SliverList.separated(
                  itemCount: _items.length + (_hasMore ? 1 : 0),
                  separatorBuilder: (_, __) => const SizedBox(height: 20),
                  itemBuilder: (context, i) {
                    if (i >= _items.length) {
                      return const Skeleton(child: ListingCardSkeleton());
                    }
                    return ListingCard(listing: _items[i], query: _q);
                  },
                ),
              )
                  // softEntrance, for a sliver.
                  .animate(value: still ? 1 : 0, autoPlay: !still)
                  .custom(
                    duration: 250.ms,
                    curve: Curves.easeOut,
                    builder: (_, v, sliver) => SliverOpacity(
                      opacity: v,
                      sliver: SliverPadding(padding: EdgeInsets.only(top: 16 * (1 - v)), sliver: sliver),
                    ),
                  ),
          ]),
        ),
      ),
    );
  }
}

class ListingCard extends StatelessWidget {
  const ListingCard({super.key, required this.listing, this.query});
  final Listing listing;
  final SearchQuery? query;

  @override
  Widget build(BuildContext context) {
    final meta = context.read<Session>().meta;
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ListingScreen(
                listingId: listing.id,
                initial: listing,
                dates: query?.dates,
                adults: query?.adults ?? 0,
                children: query?.children ?? 0,
                infants: query?.infants ?? 0,
                pets: query?.pets ?? 0)),
      ),
      borderRadius: BorderRadius.circular(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          AspectRatio(
              aspectRatio: 4 / 3,
              child: NetPhoto(listing.coverUrl, radius: 16)),
          Positioned(
            right: 8,
            top: 8,
            child: HeartButton(
              listing.id,
              style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.9)),
              color: Brand.ink,
            ),
          ),
          if (listing.instantBook)
            Positioned(
              left: 10,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999)),
                child: const Row(children: [
                  Icon(Icons.bolt_rounded, size: 14, color: Brand.greenDeep),
                  Text('Instant book',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Brand.ink)),
                ]),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text(listing.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ),
          if (listing.ratingCount > 0) ...[
            const Icon(Icons.star_rounded, size: 18, color: Brand.gold),
            Text(' ${listing.ratingAvg.toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ] else
            const Text('New', style: TextStyle(fontWeight: FontWeight.w600)),
        ]),
        Text('${meta?.categoryLabel(listing.category) ?? ''} · ${listing.area}',
            style: const TextStyle(color: Brand.muted)),
        Text(
            '${plural(listing.maxGuests, 'guest')} · ${plural(listing.bedrooms, 'bedroom')}',
            style: const TextStyle(color: Brand.muted)),
        const SizedBox(height: 4),
        Text.rich(TextSpan(children: [
          TextSpan(
              text: money(listing.nightlyPriceMinor),
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const TextSpan(text: ' night'),
        ])),
      ]),
    );
  }
}

/// The same shape as [ListingCard], shown while stays load.
class ListingCardSkeleton extends StatelessWidget {
  const ListingCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(aspectRatio: 4 / 3, child: SkeletonBox(radius: 16)),
            SizedBox(height: 10),
            Row(children: [
              Expanded(child: SkeletonText(width: 200, size: 16)),
              SkeletonText(width: 40),
            ]),
            SkeletonText(width: 160),
            SkeletonText(width: 140),
            SizedBox(height: 4),
            SkeletonText(width: 100),
          ]);
}

// ---------------------------------------------------------------------------
// Search sheet
// ---------------------------------------------------------------------------

class _SearchSheet extends StatefulWidget {
  const _SearchSheet({required this.query});
  final SearchQuery query;

  @override
  State<_SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<_SearchSheet> {
  late final _text = TextEditingController(text: widget.query.text ?? '');
  late String? _city = widget.query.city;
  late DateTimeRange? _dates = widget.query.dates;
  late int _adults = widget.query.adults;
  late int _children = widget.query.children;
  late int _infants = widget.query.infants;
  late int _pets = widget.query.pets;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cities = context.read<Session>().meta?.cities ?? const <String>[];
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(20),
          children: [
            Row(children: [
              Text('Find a stay',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const Spacer(),
              IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close)),
            ]),
            const SizedBox(height: 12),
            // Same free-text search as the website's search bar ("q").
            TextField(
              controller: _text,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                labelText: 'Search',
                hintText: 'Area, landmark or stay name',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              initialValue: _city,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Where'),
              items: [
                const DropdownMenuItem<String?>(
                    value: null, child: Text('Anywhere in India')),
                for (final c in cities)
                  DropdownMenuItem<String?>(value: c, child: Text(c)),
              ],
              onChanged: (v) => setState(() => _city = v),
            ),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final now = DateTime.now();
                final r = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(now.year, now.month, now.day),
                  lastDate: now.add(const Duration(days: 365)),
                  initialDateRange: _dates,
                  helpText: 'Check in – check out',
                );
                if (r != null) setState(() => _dates = r);
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Dates',
                  suffixIcon: _dates == null
                      ? const Icon(Icons.calendar_month_outlined)
                      : IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () => setState(() => _dates = null)),
                ),
                child: Text(_dates == null
                    ? 'Any week'
                    : dateRange(_dates!.start, _dates!.end)),
              ),
            ),
            const SizedBox(height: 16),
            // Guest breakdown
            const Text('Guests',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 8),
            _GuestRow(
              label: 'Adults',
              sub: 'Age 13+',
              value: _adults,
              min: 0,
              onChanged: (v) => setState(() => _adults = v),
            ),
            _GuestRow(
              label: 'Children',
              sub: 'Ages 2–12',
              value: _children,
              min: 0,
              onChanged: (v) => setState(() => _children = v),
            ),
            _GuestRow(
              label: 'Infants',
              sub: 'Under 2',
              value: _infants,
              min: 0,
              onChanged: (v) => setState(() => _infants = v),
            ),
            _GuestRow(
              label: 'Pets',
              sub: 'Service animals welcome',
              value: _pets,
              min: 0,
              onChanged: (v) => setState(() => _pets = v),
            ),
            const SizedBox(height: 4),
            const Text('Price, rooms, amenities and more are under Filters.',
                style: TextStyle(color: Brand.muted, fontSize: 12)),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                final text = _text.text.trim();
                widget.query
                  ..text = text.isEmpty ? null : text
                  ..city = _city
                  ..dates = _dates
                  ..adults = _adults
                  ..children = _children
                  ..infants = _infants
                  ..pets = _pets;
                Navigator.pop(context, true);
              },
              icon: const Icon(Icons.search_rounded),
              label: const Text('Search'),
            ),
          ]),
    );
  }
}

class _GuestRow extends StatelessWidget {
  const _GuestRow({
    required this.label,
    required this.sub,
    required this.value,
    required this.min,
    required this.onChanged,
  });
  final String label;
  final String sub;
  final int value;
  final int min;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(sub, style: const TextStyle(color: Brand.muted, fontSize: 12)),
          ]),
        ),
        IconButton.outlined(
          onPressed: value > min ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove),
          visualDensity: VisualDensity.compact,
        ),
        SizedBox(
          width: 36,
          child: Text(
            value == 0 ? 'Any' : '$value',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        IconButton.outlined(
          onPressed: value < 20 ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add),
          visualDensity: VisualDensity.compact,
        ),
      ]),
    );
  }
}
