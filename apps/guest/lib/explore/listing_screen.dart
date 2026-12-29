import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import '../booking/checkout_screen.dart';
import '../state/wishlist.dart';

/// A stay's page: photos, details, amenities, reviews, availability and price.
class ListingScreen extends StatefulWidget {
  const ListingScreen({
    super.key,
    required this.listingId,
    this.initial,
    this.dates,
    this.adults = 0,
    this.children = 0,
    this.infants = 0,
    this.pets = 0,
  });
  final String listingId;
  final Listing? initial;
  final DateTimeRange? dates;
  final int adults;
  final int children;
  final int infants;
  final int pets;

  @override
  State<ListingScreen> createState() => _ListingScreenState();
}

class _ListingScreenState extends State<ListingScreen> {
  Listing? _listing;
  Object? _error;
  List<Review> _reviews = [];
  Set<String> _unavailable = {};
  late DateTimeRange? _dates = widget.dates;
  late int _adults = widget.adults > 0 ? widget.adults : 1;
  late int _children = widget.children;
  late int _infants = widget.infants;
  late int _pets = widget.pets;
  Quote? _quote;
  bool _quoting = false;
  int _photo = 0;
  int? _unitId;

  ListingUnit? get _unit =>
      _listing?.units.where((u) => u.id == _unitId).firstOrNull;
  bool get _needsRoom => (_listing?.units.isNotEmpty ?? false) && _unit == null;

  Api get _api => Api(context.read<Session>().api);

  int get _totalGuests => _adults + _children;

  String get _guestLabel {
    final parts = <String>[];
    parts.add(plural(_totalGuests, 'guest'));
    if (_infants > 0) parts.add(plural(_infants, 'infant'));
    if (_pets > 0) parts.add(plural(_pets, 'pet'));
    return parts.join(', ');
  }

  @override
  void initState() {
    super.initState();
    _listing = widget.initial;
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await _api.c.get('/listings/${widget.listingId}') as Map;
      final l = Listing(((res['data'] ?? res) as Map).cast<String, dynamic>());
      setState(() {
        _listing = l;
        _error = null;
        // One room: nothing to choose.
        if (l.units.length == 1) _unitId = l.units.first.id;
        final max = _unit?.maxGuests ?? l.maxGuests;
        if (_totalGuests > max) {
          _adults = max;
          _children = 0;
        }
      });
    } catch (e) {
      setState(() => _error = e);
      return;
    }
    _loadReviews();
    _loadAvailability();
    if (_dates != null) _getQuote();
  }

  Future<void> _loadReviews() async {
    try {
      final page = PageResult.parse(
          await _api.c.get('/listings/${widget.listingId}/reviews'), Review.new);
      if (mounted) setState(() => _reviews = page.items);
    } catch (_) {}
  }

  Future<void> _loadAvailability() async {
    try {
      final res = await _api.c.get('/listings/${widget.listingId}/availability',
          query: {if (_unitId != null) 'unit_id': '$_unitId'}) as Map;
      if (mounted) {
        setState(() => _unavailable =
            (res['unavailable'] as List).map((e) => '$e').toSet());
      }
    } catch (_) {}
  }

  Future<void> _getQuote() async {
    if (_dates == null) return;
    // The server prices a room, not the whole property, once rooms exist.
    if (_needsRoom) return setState(() => _quote = null);
    setState(() => _quoting = true);
    try {
      final res = await _api.c.get('/listings/${widget.listingId}/quote',
          query: {
            'check_in': ymd(_dates!.start),
            'check_out': ymd(_dates!.end),
            'guests': '$_totalGuests',
            if (_unitId != null) 'unit_id': '$_unitId',
          });
      if (mounted) {
        setState(() => _quote = Quote((res as Map).cast<String, dynamic>()));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _quote = null);
        showSnack(context, errorText(e), error: true);
      }
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  Future<void> _pickDates() async {
    final l = _listing;
    if (l == null) return;
    final r = await showModalBottomSheet<DateTimeRange>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AvailabilitySheet(
        unavailable: _unavailable,
        initial: _dates,
        minNights: l.minNights,
        maxNights: l.maxNights,
      ),
    );
    if (r != null) {
      setState(() => _dates = r);
      _getQuote();
    }
  }

  Future<void> _pickGuests() async {
    final l = _listing;
    if (l == null) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _GuestPickerSheet(
        maxGuests: _unit?.maxGuests ?? l.maxGuests,
        adults: _adults,
        children: _children,
        infants: _infants,
        pets: _pets,
        onSave: (a, c, i, p) => setState(() {
          _adults = a;
          _children = c;
          _infants = i;
          _pets = p;
        }),
      ),
    );
    _getQuote();
  }

  void _pickRoom(ListingUnit u) {
    setState(() {
      _unitId = u.id;
      if (_totalGuests > u.maxGuests) {
        _adults = u.maxGuests;
        _children = 0;
      }
    });
    _loadAvailability();
    _getQuote();
  }

  Future<void> _reserve() async {
    final l = _listing!;
    if (_needsRoom) {
      showSnack(context, 'Choose a room first.', error: true);
      return;
    }
    if (_dates == null) return _pickDates();
    if (!await requireSignIn(context, reason: 'Sign in to book this stay.')) {
      return;
    }
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => CheckoutScreen(
                listing: l,
                dates: _dates!,
                unitId: _unitId,
                adults: _adults,
                children: _children,
                infants: _infants,
                pets: _pets,
              )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = _listing;
    if (l == null) {
      if (_error == null) return const _ListingSkeleton();
      return Scaffold(
        appBar: AppBar(),
        body: ErrorRetry(message: errorText(_error!), onRetry: _load),
      );
    }
    final meta = context.watch<Session>().meta;
    final saved = context.watch<Wishlist>().contains(l.id);
    final photos = l.photos;

    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(
          expandedHeight: 300,
          pinned: true,
          actions: [
            IconButton.filledTonal(
              onPressed: () => context.read<Wishlist>().toggle(context, l.id),
              icon: Icon(
                  saved
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: saved ? const Color(0xFFE11D48) : null),
            ),
            const SizedBox(width: 8),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: photos.isEmpty
                ? const NetPhoto(null, radius: 0)
                : Stack(fit: StackFit.expand, children: [
                    PageView.builder(
                      itemCount: photos.length,
                      onPageChanged: (i) => setState(() => _photo = i),
                      itemBuilder: (_, i) => GestureDetector(
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    _Gallery(photos: photos, start: i))),
                        child: NetPhoto(photos[i].url, radius: 0),
                      ),
                    ),
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(999)),
                        child: Text('${_photo + 1} / ${photos.length}',
                            style: const TextStyle(color: Colors.white)),
                      ),
                    ),
                  ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.title,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('${meta?.categoryLabel(l.category) ?? ''} in ${l.area}',
                  style: const TextStyle(color: Brand.muted)),
              const SizedBox(height: 4),
              Text(
                  '${plural(l.maxGuests, 'guest')} · ${plural(l.bedrooms, 'bedroom')} · ${plural(l.beds, 'bed')} · '
                  '${l.bathrooms % 1 == 0 ? l.bathrooms.toInt() : l.bathrooms} bath'),
              const SizedBox(height: 8),
              Row(children: [
                if (l.ratingCount > 0) ...[
                  const Icon(Icons.star_rounded, color: Brand.gold, size: 20),
                  Text(
                      ' ${l.ratingAvg.toStringAsFixed(2)} · ${plural(l.ratingCount, 'review')}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ] else
                  const Text('New on UrbanBnB',
                      style: TextStyle(fontWeight: FontWeight.w700)),
              ]),
              if (l.units.length > 1) ...[
                const Divider(height: 32),
                const Text('Choose a room',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                for (final u in l.units)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                        u.id == _unitId
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: u.id == _unitId ? Brand.greenDeep : Brand.muted),
                    title: Text(u.name),
                    subtitle: Text(
                        'Up to ${plural(u.maxGuests, 'guest')} · ${money(u.nightlyPriceMinor)} night'),
                    onTap: () => _pickRoom(u),
                  ),
              ],
              const Divider(height: 32),
              Row(children: [
                const CircleAvatar(
                    backgroundColor: Brand.forest,
                    child: Icon(Icons.person, color: Colors.white)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Hosted by ${l.hostName}',
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        if (l.hostVerified)
                          const Row(children: [
                            Icon(Icons.verified_rounded,
                                size: 16, color: Brand.greenDeep),
                            SizedBox(width: 4),
                            Text('ID, PAN and property verified',
                                style: TextStyle(
                                    color: Brand.muted, fontSize: 13)),
                          ]),
                      ]),
                ),
              ]),
              const Divider(height: 32),
              _Protection(l.cancellationSummary),
              const Divider(height: 32),
              Text(l.description),
              if (l.amenities.isNotEmpty) ...[
                const SectionTitle('What this place offers',
                    padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final a in l.amenities)
                    Chip(
                        avatar: const Icon(Icons.check_rounded, size: 16),
                        label: Text(meta?.amenityLabel(a) ?? a)),
                ]),
              ],
              const SectionTitle('House rules',
                  padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
              InfoRow('Check-in',
                  l.checkInTime != null ? 'After ${l.checkInTime}' : 'Flexible'),
              InfoRow('Check-out',
                  l.checkOutTime != null ? 'Before ${l.checkOutTime}' : 'Flexible'),
              InfoRow('Minimum stay', plural(l.minNights, 'night')),
              if (l.maxNights != null)
                InfoRow('Maximum stay', plural(l.maxNights!, 'night')),
              const SectionTitle('Where you will be',
                  padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
              Text(l.area),
              const SizedBox(height: 4),
              const Text(
                  'The exact address is shared once your host accepts the booking.',
                  style: TextStyle(color: Brand.muted, fontSize: 13)),
              TextButton.icon(
                onPressed: () => openUrl(context,
                    'https://www.google.com/maps/search/?api=1&query=${l.latitude},${l.longitude}',
                    external: true),
                icon: const Icon(Icons.map_outlined),
                label: const Text('See the area on a map'),
              ),
              SectionTitle(
                l.ratingCount > 0 ? 'Reviews' : 'No reviews yet',
                padding: const EdgeInsets.fromLTRB(0, 24, 0, 8),
                trailing: _reviews.length > 3
                    ? TextButton(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => _AllReviews(
                                    reviews: _reviews, title: l.title))),
                        child: const Text('Show all'),
                      )
                    : null,
              ),
              for (final r in _reviews.take(3)) ReviewTile(r),
              const SizedBox(height: 100),
            ]),
          ),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration:
              const BoxDecoration(border: Border(top: BorderSide(color: Brand.line))),
          child: Row(children: [
            Expanded(
              child: InkWell(
                onTap: _pickDates,
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_quote != null && _dates != null) ...[
                        Text('${money(_quote!.totalMinor)} total',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 16)),
                        Text(dateRange(_dates!.start, _dates!.end),
                            style: const TextStyle(
                                decoration: TextDecoration.underline,
                                fontSize: 13)),
                      ] else ...[
                        Text.rich(TextSpan(children: [
                          TextSpan(
                              text: money(l.nightlyPriceMinor),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 16)),
                          const TextSpan(text: ' night'),
                        ])),
                        Text(
                            _dates == null
                                ? 'Choose dates'
                                : (_quoting
                                    ? 'Checking price…'
                                    : dateRange(_dates!.start, _dates!.end)),
                            style: const TextStyle(
                                decoration: TextDecoration.underline,
                                fontSize: 13)),
                      ],
                    ]),
              ),
            ),
            if (_dates != null)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  onTap: _pickGuests,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      border: Border.all(color: Brand.line),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(_guestLabel,
                          style: const TextStyle(fontSize: 13)),
                      const SizedBox(width: 4),
                      const Icon(Icons.expand_more, size: 16),
                    ]),
                  ),
                ),
              ),
            FilledButton(
              onPressed:
                  (_quote != null && !_quote!.available) ? null : _reserve,
              child: Text(_dates == null
                  ? 'Check dates'
                  : (_quote != null && !_quote!.available
                      ? 'Not available'
                      : (l.instantBook ? 'Book' : 'Reserve'))),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Guest picker bottom sheet (used from listing bottom bar)
// ---------------------------------------------------------------------------

/// The listing page while it loads: photo, title, details, and the bar with the price.
class _ListingSkeleton extends StatelessWidget {
  const _ListingSkeleton();

  @override
  Widget build(BuildContext context) => Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(backgroundColor: Colors.transparent),
        body: SkeletonList(padding: EdgeInsets.zero, children: [
          SkeletonBox(
              height: 300 + MediaQuery.paddingOf(context).top, radius: 0),
          const Padding(
            padding: EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SkeletonText(width: 260, size: 24, lineHeight: 1.33),
              SizedBox(height: 4),
              SkeletonText(width: 180),
              SizedBox(height: 4),
              SkeletonText(width: 240),
              SizedBox(height: 8),
              SkeletonText(width: 130),
              Divider(height: 32),
              Row(children: [
                SkeletonBox(width: 40, height: 40, radius: 20),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonText(width: 150),
                        SkeletonText(width: 180, size: 13),
                      ]),
                ),
              ]),
              Divider(height: 32),
              SkeletonText(lines: 3),
              Divider(height: 32),
              SkeletonText(lines: 5),
            ]),
          ),
        ]),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Brand.line))),
            child: const Skeleton(
              child: Row(children: [
                Expanded(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonText(width: 100, size: 16),
                        SkeletonText(width: 84, size: 13),
                      ]),
                ),
                SizedBox(width: 128, child: SkeletonBox.button()),
              ]),
            ),
          ),
        ),
      );
}

class _GuestPickerSheet extends StatefulWidget {
  const _GuestPickerSheet({
    required this.maxGuests,
    required this.adults,
    required this.children,
    required this.infants,
    required this.pets,
    required this.onSave,
  });
  final int maxGuests;
  final int adults;
  final int children;
  final int infants;
  final int pets;
  final void Function(int adults, int children, int infants, int pets) onSave;

  @override
  State<_GuestPickerSheet> createState() => _GuestPickerSheetState();
}

class _GuestPickerSheetState extends State<_GuestPickerSheet> {
  late int _adults = widget.adults;
  late int _children = widget.children;
  late int _infants = widget.infants;
  late int _pets = widget.pets;

  int get _total => _adults + _children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Text('Guests',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const Spacer(),
            IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close)),
          ]),
          const SizedBox(height: 8),
          _Row(
            label: 'Adults',
            sub: 'Age 13+',
            value: _adults,
            min: 1,
            max: widget.maxGuests,
            canIncrease: _total < widget.maxGuests,
            onChanged: (v) => setState(() => _adults = v),
          ),
          _Row(
            label: 'Children',
            sub: 'Ages 2–12',
            value: _children,
            min: 0,
            max: widget.maxGuests,
            canIncrease: _total < widget.maxGuests,
            onChanged: (v) => setState(() => _children = v),
          ),
          _Row(
            label: 'Infants',
            sub: 'Under 2',
            value: _infants,
            min: 0,
            max: 5,
            canIncrease: _infants < 5,
            onChanged: (v) => setState(() => _infants = v),
          ),
          _Row(
            label: 'Pets',
            sub: 'Service animals welcome',
            value: _pets,
            min: 0,
            max: 5,
            canIncrease: _pets < 5,
            onChanged: (v) => setState(() => _pets = v),
          ),
          const SizedBox(height: 12),
          Text('This place has a max of ${plural(widget.maxGuests, 'guest')} (not counting infants).',
              style: const TextStyle(color: Brand.muted, fontSize: 12)),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () {
              widget.onSave(_adults, _children, _infants, _pets);
              Navigator.pop(context);
            },
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: const Text('Save'),
          ),
        ]),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.sub,
    required this.value,
    required this.min,
    required this.max,
    required this.canIncrease,
    required this.onChanged,
  });
  final String label;
  final String sub;
  final int value;
  final int min;
  final int max;
  final bool canIncrease;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(sub,
                style: const TextStyle(color: Brand.muted, fontSize: 12)),
          ]),
        ),
        IconButton.outlined(
          onPressed: value > min ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 36,
          child: Text('$value',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        ),
        IconButton.outlined(
          onPressed: canIncrease ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add),
        ),
      ]),
    );
  }
}

/// Small wrapper so screens can read the API client tersely.
class Api {
  Api(this.c);
  final ApiClient c;
}

class _Protection extends StatelessWidget {
  const _Protection(this.cancellation);
  final String? cancellation;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Brand.wash, borderRadius: BorderRadius.circular(14)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.verified_user_rounded, color: Brand.greenDeep),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'UrbanBnB Protection: your payment is held safely and only reaches the host ${context.watch<Session>().payoutTiming}.'
              '${cancellation == null ? '' : ' Cancellation: $cancellation'}',
              style: const TextStyle(color: Brand.forest),
            ),
          ),
        ]),
      );
}

class ReviewTile extends StatelessWidget {
  const ReviewTile(this.r, {super.key, this.trailing});
  final Review r;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Avatar(
                url: r.authorAvatar,
                initials:
                    r.author.isEmpty ? '?' : r.author[0].toUpperCase(),
                size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.author,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                        r.createdAt != null ? dayMonthYear(r.createdAt!) : '',
                        style:
                            const TextStyle(color: Brand.muted, fontSize: 12)),
                  ]),
            ),
            RatingStars(r.rating),
          ]),
          const SizedBox(height: 8),
          Text(r.comment),
          if (r.hostReply != null)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: Brand.shell,
                  borderRadius: BorderRadius.circular(10)),
              child: Text('Host replied: ${r.hostReply}',
                  style: const TextStyle(fontSize: 13)),
            ),
          if (trailing != null) trailing!,
        ]),
      );
}

class _AllReviews extends StatelessWidget {
  const _AllReviews({required this.reviews, required this.title});
  final List<Review> reviews;
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Reviews')),
        body: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: reviews.length,
          separatorBuilder: (_, __) => const Divider(),
          itemBuilder: (_, i) => ReviewTile(reviews[i]),
        ),
      );
}

class _Gallery extends StatelessWidget {
  const _Gallery({required this.photos, required this.start});
  final List<Photo> photos;
  final int start;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
            backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: PageView.builder(
          controller: PageController(initialPage: start),
          itemCount: photos.length,
          itemBuilder: (_, i) => InteractiveViewer(
              child: Center(
                  child: NetPhoto(photos[i].url,
                      radius: 0, fit: BoxFit.contain))),
        ),
      );
}

/// Calendar that greys out taken nights and returns a check-in/check-out range.
class AvailabilitySheet extends StatefulWidget {
  const AvailabilitySheet(
      {super.key,
      required this.unavailable,
      this.initial,
      this.minNights = 1,
      this.maxNights});
  final Set<String> unavailable;
  final DateTimeRange? initial;
  final int minNights;
  final int? maxNights;

  @override
  State<AvailabilitySheet> createState() => _AvailabilitySheetState();
}

class _AvailabilitySheetState extends State<AvailabilitySheet> {
  late DateTime? _start = widget.initial?.start;
  late DateTime? _end = widget.initial?.end;
  late DateTime _focused = widget.initial?.start ?? DateTime.now();
  String? _message;

  bool _taken(DateTime d) => widget.unavailable.contains(ymd(d));

  bool _rangeFree(DateTime a, DateTime b) {
    for (var d = a; d.isBefore(b); d = d.add(const Duration(days: 1))) {
      if (_taken(d)) return false;
    }
    return true;
  }

  void _onSelect(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    setState(() {
      _message = null;
      if (_start == null || _end != null || !d.isAfter(_start!)) {
        if (_taken(d)) {
          _message = 'That night is already booked.';
          return;
        }
        _start = d;
        _end = null;
        return;
      }
      final nights = d.difference(_start!).inDays;
      if (!_rangeFree(_start!, d)) {
        _message = 'Some nights in between are already booked.';
        return;
      }
      if (nights < widget.minNights) {
        _message = 'Minimum stay is ${plural(widget.minNights, 'night')}.';
        return;
      }
      if (widget.maxNights != null && nights > widget.maxNights!) {
        _message = 'Maximum stay is ${plural(widget.maxNights!, 'night')}.';
        return;
      }
      _end = d;
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Text(
              _start == null
                  ? 'Choose check-in'
                  : (_end == null
                      ? 'Now choose check-out'
                      : '${plural(_end!.difference(_start!).inDays, 'night')} · ${dateRange(_start!, _end!)}'),
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          TextButton(
              onPressed: () => setState(() => _start = _end = null),
              child: const Text('Clear')),
        ]),
        TableCalendar<void>(
          firstDay: DateTime(today.year, today.month, today.day),
          lastDay: today.add(const Duration(days: 365)),
          focusedDay: _focused,
          startingDayOfWeek: StartingDayOfWeek.monday,
          headerStyle: const HeaderStyle(
              formatButtonVisible: false, titleCentered: true),
          rangeStartDay: _start,
          rangeEndDay: _end,
          rangeSelectionMode: RangeSelectionMode.toggledOn,
          onRangeSelected: (start, end, focused) {
            _focused = focused;
            _onSelect(end ?? start ?? focused);
          },
          onDaySelected: (day, focused) {
            _focused = focused;
            _onSelect(day);
          },
          onPageChanged: (f) => _focused = f,
          enabledDayPredicate: (d) =>
              !_taken(d) ||
              (_start != null && _end == null && d.isAfter(_start!)),
          calendarStyle: const CalendarStyle(
            rangeHighlightColor: Brand.wash,
            rangeStartDecoration:
                BoxDecoration(color: Brand.green, shape: BoxShape.circle),
            rangeEndDecoration:
                BoxDecoration(color: Brand.green, shape: BoxShape.circle),
            todayDecoration:
                BoxDecoration(color: Brand.shell, shape: BoxShape.circle),
            todayTextStyle: TextStyle(color: Brand.ink),
            disabledTextStyle: TextStyle(
                color: Color(0xFFBDBDBD),
                decoration: TextDecoration.lineThrough),
          ),
        ),
        if (_message != null)
          Padding(
              padding: const EdgeInsets.all(8),
              child:
                  Text(_message!, style: const TextStyle(color: Brand.danger))),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: (_start != null && _end != null)
              ? () => Navigator.pop(
                  context, DateTimeRange(start: _start!, end: _end!))
              : null,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          child: const Text('Save dates'),
        ),
      ]),
    );
  }
}
