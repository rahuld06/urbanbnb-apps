import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import '../calendar/calendar_screens.dart';

class ListingsScreen extends StatefulWidget {
  const ListingsScreen({super.key});

  @override
  State<ListingsScreen> createState() => _ListingsScreenState();
}

class _ListingsScreenState extends State<ListingsScreen> {
  final _key = GlobalKey<AsyncViewState<List<Listing>>>();

  @override
  Widget build(BuildContext context) {
    final api = context.read<Session>().api;
    return Scaffold(
      appBar: AppBar(title: const Text('Your listings')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(context,
              MaterialPageRoute(builder: (_) => const ListingFormScreen()));
          _key.currentState?.reload();
        },
        icon: const Icon(Icons.add_home_outlined),
        label: const Text('New listing'),
      ),
      body: AsyncView<List<Listing>>(
        skeleton: SkeletonList(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          separator: const SizedBox(height: 12),
          children: List.filled(
              7, const SkeletonPhotoCard(photoHeight: 100, lines: 2)),
        ),
        key: _key,
        load: () async =>
            PageResult.parse(await api.get('/host/listings'), Listing.new)
                .items,
        builder: (context, items, reload) => items.isEmpty
            ? const EmptyState(
                icon: Icons.add_home_work_outlined,
                title: 'List your first place',
                message:
                    'Add the details, upload photos, and send it for review. Most places go live within a day.')
            : RefreshIndicator(
                onRefresh: reload,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final l = items[i];
                    final status = l.status;
                    final tone = switch (status) {
                      'approved' => ChipTone.good,
                      'pending_approval' => ChipTone.warn,
                      'rejected' => ChipTone.bad,
                      _ => ChipTone.neutral,
                    };
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () async {
                          await Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      ListingManageScreen(listingId: l.id)));
                          reload();
                        },
                        child: Row(children: [
                          SizedBox(
                              width: 110,
                              height: 100,
                              child: NetPhoto(l.coverUrl, radius: 0)),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    StatusChip(listingStatusLabel(status),
                                        tone: tone),
                                    const SizedBox(height: 6),
                                    Text(l.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800)),
                                    Text(
                                        '${l.area} · ${money(l.nightlyPriceMinor)}/night',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            color: Brand.muted)),
                                  ]),
                            ),
                          ),
                        ]),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}

/// Hub for one listing: status, photos, details, calendar, submit for review.
class ListingManageScreen extends StatefulWidget {
  const ListingManageScreen({super.key, required this.listingId});
  final String listingId;

  @override
  State<ListingManageScreen> createState() => _ListingManageScreenState();
}

class _ListingManageScreenState extends State<ListingManageScreen> {
  final _key = GlobalKey<AsyncViewState<Listing>>();

  ApiClient get _api => context.read<Session>().api;

  Future<Listing> _load() async {
    final res = (await _api.get('/host/listings/${widget.listingId}') as Map)
        .cast<String, dynamic>();
    return Listing(((res['data'] ?? res) as Map).cast<String, dynamic>());
  }

  final _removedPhotos = <int>{};

  Future<void> _addPhotos(Listing l) async {
    final picked =
        await ImagePicker().pickMultiImage(imageQuality: 88, maxWidth: 2400);
    if (picked.isEmpty || !mounted) return;
    var ok = 0;
    String? lastError;
    showSnack(context, 'Uploading ${plural(picked.length, 'photo')}…');
    for (final p in picked) {
      try {
        await _api.upload('/host/listings/${l.id}/photos',
            files: [UploadFile('photo', p.path, filename: p.name)]);
        ok++;
      } catch (e) {
        lastError = errorText(e);
      }
    }
    if (!mounted) return;
    showSnack(
        context,
        lastError == null
            ? '${plural(ok, 'photo')} added.'
            : '$ok added. $lastError',
        error: lastError != null);
    _key.currentState?.reload();
  }

  Future<void> _deletePhoto(Listing l, Photo p) async {
    if (p.id == null) return;
    if (!await confirm(
        context, 'Remove this photo?', 'It is deleted from the listing.',
        yes: 'Remove', destructive: true)) {
      return;
    }
    // Gone at once; it comes back if the server refuses.
    setState(() => _removedPhotos.add(p.id!));
    try {
      await _api.delete('/host/listings/${l.id}/photos/${p.id}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _removedPhotos.remove(p.id));
      showSnack(context, errorText(e), error: true);
    }
  }

  Future<void> _submit(Listing l) async {
    try {
      await _api.post('/host/listings/${l.id}/submit');
      if (mounted) {
        showSnack(
            context, 'Sent for review. We check new places within a day.');
      }
      _key.currentState?.reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  Future<void> _archive(Listing l) async {
    if (!await confirm(context, 'Archive this listing?',
        'It disappears from search. Listings with upcoming bookings cannot be archived.',
        yes: 'Archive', destructive: true)) {
      return;
    }
    try {
      await _api.delete('/host/listings/${l.id}');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final minPhotos = context.read<Session>().meta?.minListingPhotos ?? 5;
    return Scaffold(
      appBar: AppBar(title: const Text('Manage listing')),
      body: AsyncView<Listing>(
        skeleton: SkeletonList(children: [
          const SkeletonText(width: 240, size: 22, lineHeight: 1.27),
          const SizedBox(height: 6),
          const Row(children: [
            SkeletonChip(),
            SizedBox(width: 8),
            SkeletonText(width: 110),
          ]),
          // As tall as the "Add" button beside the real title.
          const Padding(
            padding: EdgeInsets.fromLTRB(0, 20, 0, 8),
            child: SizedBox(
              height: 48,
              child: Row(children: [
                Expanded(child: SkeletonText(width: 100, size: 16)),
                SkeletonText(width: 60),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: List.filled(6, const SkeletonBox()),
          ),
          const SizedBox(height: 20),
          const SkeletonRepeat(2, SkeletonTile(
                leading: 24, subtitles: 0, contentPadding: EdgeInsets.zero)),
        ]),
        key: _key,
        load: _load,
        builder: (context, l, reload) {
          final photos = l.photos.where((p) => !_removedPhotos.contains(p.id)).toList();
          final canSubmit = l.status == 'draft' || l.status == 'rejected';
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Text(l.title,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Row(children: [
                StatusChip(listingStatusLabel(l.status)),
                const SizedBox(width: 8),
                Text(l.area)
              ]),
              if (l.status == 'rejected' && l.rejectionReason != null)
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: const Color(0xFFFDF3F1),
                      borderRadius: BorderRadius.circular(12)),
                  child: Text('What to change: ${l.rejectionReason}',
                      style: const TextStyle(color: Brand.danger)),
                ),
              SectionTitle('Photos (${photos.length})',
                  padding: const EdgeInsets.fromLTRB(0, 20, 0, 8),
                  trailing: TextButton.icon(
                      onPressed: () => _addPhotos(l),
                      icon: const Icon(Icons.add_a_photo_outlined),
                      label: const Text('Add'))),
              if (photos.length < minPhotos)
                Text(
                    'Add at least $minPhotos photos, each at least 1024 pixels wide. Light, wide shots of every room work best.',
                    style: const TextStyle(color: Brand.muted, fontSize: 13)),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8),
                itemCount: photos.length,
                itemBuilder: (_, i) => Stack(fit: StackFit.expand, children: [
                  NetPhoto(photos[i].url),
                  Positioned(
                    right: 2,
                    top: 2,
                    child: IconButton.filledTonal(
                      visualDensity: VisualDensity.compact,
                      iconSize: 16,
                      onPressed: () => _deletePhoto(l, photos[i]),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                  if (i == 0)
                    Positioned(
                      left: 4,
                      bottom: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        color: Colors.black54,
                        child: const Text('Cover',
                            style:
                                TextStyle(color: Colors.white, fontSize: 11)),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 20),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.edit_note_rounded),
                title: const Text('Edit details and price'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => ListingFormScreen(existing: l)));
                  reload();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_month_outlined),
                title: const Text('Calendar and availability'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ListingCalendarScreen(
                            listingId: l.id, title: l.title))),
              ),
              const SizedBox(height: 16),
              if (canSubmit)
                BusyButton(
                  label: 'Send for review',
                  icon: Icons.send_rounded,
                  onPressed:
                      photos.length < minPhotos ? null : () => _submit(l),
                ),
              if (l.status == 'pending_approval')
                const Text('In review. You will get an email when it is live.',
                    textAlign: TextAlign.center),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => _archive(l),
                style: TextButton.styleFrom(foregroundColor: Brand.danger),
                child: const Text('Archive listing'),
              ),
            ]),
          );
        },
      ),
    );
  }
}

/// Create or edit a listing. Same fields as the website's host form.
class ListingFormScreen extends StatefulWidget {
  const ListingFormScreen({super.key, this.existing});
  final Listing? existing;

  @override
  State<ListingFormScreen> createState() => _ListingFormScreenState();
}

class _ListingFormScreenState extends State<ListingFormScreen> {
  late final Map<String, dynamic> r = widget.existing?.raw ?? const {};
  late final _title = TextEditingController(text: '${r['title'] ?? ''}');
  late final _description =
      TextEditingController(text: '${r['description'] ?? ''}');
  late String? _category = r['category'] as String?;
  late final _address1 =
      TextEditingController(text: '${r['address_line1'] ?? ''}');
  late final _address2 =
      TextEditingController(text: '${r['address_line2'] ?? ''}');
  late final _locality = TextEditingController(text: '${r['locality'] ?? ''}');
  late final _city = TextEditingController(text: '${r['city'] ?? ''}');
  late final _state = TextEditingController(text: '${r['state'] ?? ''}');
  late final _postal = TextEditingController(text: '${r['postal_code'] ?? ''}');
  late final _coords = TextEditingController(
      text: r['latitude'] != null ? '${r['latitude']}, ${r['longitude']}' : '');
  late int _guests = (r['max_guests'] as num?)?.toInt() ?? 2;
  late int _bedrooms = (r['bedrooms'] as num?)?.toInt() ?? 1;
  late int _beds = (r['beds'] as num?)?.toInt() ?? 1;
  late double _baths = (r['bathrooms'] as num?)?.toDouble() ?? 1;
  late final Set<String> _amenities = {
    ...((r['amenities'] as List?) ?? const []).map((e) => '$e')
  };
  late final _price = TextEditingController(
      text: fromMinor((r['nightly_price_minor'] as num?)?.toInt()));
  late final _cleaning = TextEditingController(
      text: fromMinor((r['cleaning_fee_minor'] as num?)?.toInt()));
  late final _deposit = TextEditingController(
      text: fromMinor((r['security_deposit_minor'] as num?)?.toInt()));
  late String _checkIn = '${r['check_in_time'] ?? '14:00'}';
  late String _checkOut = '${r['check_out_time'] ?? '11:00'}';
  late final _minNights =
      TextEditingController(text: '${r['min_nights'] ?? 1}');
  late final _maxNights = TextEditingController(
      text: r['max_nights'] != null ? '${r['max_nights']}' : '30');
  late bool _instant = r['instant_book'] == true;
  ApiException? _error;

  bool get _editing => widget.existing != null;

  Widget _counter(String label, num value, void Function(num) set,
          {num step = 1, num min = 0}) =>
      Row(children: [
        Expanded(child: Text(label)),
        IconButton.outlined(
            onPressed: value - step >= min ? () => set(value - step) : null,
            icon: const Icon(Icons.remove)),
        SizedBox(
            width: 44,
            child: Text(value % 1 == 0 ? '${value.toInt()}' : '$value',
                textAlign: TextAlign.center)),
        IconButton.outlined(
            onPressed: () => set(value + step), icon: const Icon(Icons.add)),
      ]);

  Future<void> _pickTime(bool checkIn) async {
    final parts = (checkIn ? _checkIn : _checkOut).split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
          hour: int.tryParse(parts[0]) ?? 12,
          minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0),
    );
    if (t == null) return;
    final s =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    setState(() => checkIn ? _checkIn = s : _checkOut = s);
  }

  Future<void> _save() async {
    setState(() => _error = null);
    final coords =
        _coords.text.split(',').map((e) => double.tryParse(e.trim())).toList();
    if (coords.length != 2 || coords.contains(null)) {
      setState(() => _error = ApiException(
              'Enter the map location as "latitude, longitude", e.g. 25.5788, 91.8933',
              fieldErrors: {
                'latitude': ['Enter the location as "latitude, longitude"']
              }));
      return;
    }
    final body = <String, dynamic>{
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'category': _category,
      'address_line1': _address1.text.trim(),
      'address_line2':
          _address2.text.trim().isEmpty ? null : _address2.text.trim(),
      'locality': _locality.text.trim().isEmpty ? null : _locality.text.trim(),
      'city': _city.text.trim(),
      'state': _state.text.trim().isEmpty ? null : _state.text.trim(),
      'postal_code': _postal.text.trim().isEmpty ? null : _postal.text.trim(),
      'country_code': 'IN',
      'latitude': coords[0],
      'longitude': coords[1],
      'timezone': 'Asia/Kolkata',
      'max_guests': _guests,
      'bedrooms': _bedrooms,
      'beds': _beds,
      'bathrooms': _baths,
      'amenities': _amenities.toList(),
      'currency': 'INR',
      'nightly_price_minor': toMinor(_price.text),
      'cleaning_fee_minor': toMinor(_cleaning.text),
      'security_deposit_minor': toMinor(_deposit.text),
      'check_in_time': _checkIn,
      'check_out_time': _checkOut,
      'min_nights': int.tryParse(_minNights.text) ?? 1,
      'max_nights': int.tryParse(_maxNights.text) ?? 30,
      'instant_book': _instant,
    };
    try {
      final api = context.read<Session>().api;
      if (_editing) {
        await api.patch('/host/listings/${widget.existing!.id}', body);
        if (mounted) {
          showSnack(context, 'Saved.');
          Navigator.pop(context);
        }
      } else {
        final res = (await api.post('/host/listings', body) as Map)
            .cast<String, dynamic>();
        final created =
            Listing(((res['data'] ?? res) as Map).cast<String, dynamic>());
        if (mounted) {
          showSnack(context, 'Saved as a draft. Now add photos.');
          Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                  builder: (_) => ListingManageScreen(listingId: created.id)));
        }
      }
    } on ApiException catch (e) {
      setState(() => _error = e);
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final meta = context.read<Session>().meta;
    final e = _error;
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Edit listing' : 'New listing')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const SectionTitle('The basics',
            padding: EdgeInsets.fromLTRB(0, 0, 0, 8)),
        TextField(
            controller: _title,
            decoration: InputDecoration(
                labelText: 'Title', errorText: e?.field('title'))),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _category,
          isExpanded: true,
          decoration: InputDecoration(
              labelText: 'Type of place', errorText: e?.field('category')),
          items: [
            for (final c in meta?.categories ?? const <Option>[])
              DropdownMenuItem(value: c.value, child: Text(c.label))
          ],
          onChanged: (v) => setState(() => _category = v),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _description,
          minLines: 5,
          maxLines: 12,
          decoration: InputDecoration(
              labelText: 'Description',
              alignLabelWithHint: true,
              errorText: e?.field('description')),
        ),
        const SectionTitle('Location',
            padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
        const Text('Guests only see the area until you accept their booking.',
            style: TextStyle(color: Brand.muted, fontSize: 13)),
        const SizedBox(height: 8),
        TextField(
            controller: _address1,
            decoration: InputDecoration(
                labelText: 'Address line 1',
                errorText: e?.field('address_line1'))),
        const SizedBox(height: 12),
        TextField(
            controller: _address2,
            decoration:
                const InputDecoration(labelText: 'Address line 2 (optional)')),
        const SizedBox(height: 12),
        TextField(
            controller: _locality,
            decoration:
                const InputDecoration(labelText: 'Locality / neighbourhood')),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
              child: TextField(
                  controller: _city,
                  decoration: InputDecoration(
                      labelText: 'City', errorText: e?.field('city')))),
          const SizedBox(width: 12),
          Expanded(
              child: TextField(
                  controller: _state,
                  decoration: const InputDecoration(labelText: 'State'))),
        ]),
        const SizedBox(height: 12),
        TextField(
            controller: _postal,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'PIN code')),
        const SizedBox(height: 12),
        TextField(
          controller: _coords,
          keyboardType: const TextInputType.numberWithOptions(
              decimal: true, signed: true),
          decoration: InputDecoration(
            labelText: 'Map location (latitude, longitude)',
            hintText: '25.5788, 91.8933',
            helperText:
                'In Google Maps, long-press your place and copy the numbers shown.',
            helperMaxLines: 2,
            errorText: e?.field('latitude') ?? e?.field('longitude'),
          ),
        ),
        const SectionTitle('Space', padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
        _counter('Guests', _guests, (v) => setState(() => _guests = v.toInt()),
            min: 1),
        _counter('Bedrooms', _bedrooms,
            (v) => setState(() => _bedrooms = v.toInt())),
        _counter('Beds', _beds, (v) => setState(() => _beds = v.toInt())),
        _counter(
            'Bathrooms', _baths, (v) => setState(() => _baths = v.toDouble()),
            step: 0.5),
        const SectionTitle('Amenities',
            padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in meta?.amenities ?? const <Option>[])
            FilterChip(
              label: Text(a.label),
              selected: _amenities.contains(a.value),
              onSelected: (s) => setState(() =>
                  s ? _amenities.add(a.value) : _amenities.remove(a.value)),
            ),
        ]),
        const SectionTitle('Price', padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
        TextField(
          controller: _price,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
              labelText: 'Price per night (₹)',
              errorText: e?.field('nightly_price_minor'),
              prefixText: '₹ '),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
                controller: _cleaning,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Cleaning fee', prefixText: '₹ ')),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
                controller: _deposit,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Security deposit', prefixText: '₹ ')),
          ),
        ]),
        const SizedBox(height: 4),
        const Text(
            'UrbanBnB keeps a small commission from each stay; you see the exact amount on every booking.',
            style: TextStyle(color: Brand.muted, fontSize: 12)),
        const SectionTitle('House rules',
            padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
        Row(children: [
          Expanded(
              child: OutlinedButton(
                  onPressed: () => _pickTime(true),
                  child: Text('Check-in after $_checkIn'))),
          const SizedBox(width: 12),
          Expanded(
              child: OutlinedButton(
                  onPressed: () => _pickTime(false),
                  child: Text('Check-out by $_checkOut'))),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
                controller: _minNights,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                    labelText: 'Min nights',
                    errorText: e?.field('min_nights'))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
                controller: _maxNights,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                    labelText: 'Max nights',
                    errorText: e?.field('max_nights'))),
          ),
        ]),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Instant book'),
          subtitle:
              const Text('Guests can book without waiting for you to accept'),
          value: _instant,
          onChanged: (v) => setState(() => _instant = v),
        ),
        const SizedBox(height: 16),
        BusyButton(
            label: _editing ? 'Save changes' : 'Save and add photos',
            onPressed: _save),
        const SizedBox(height: 32),
      ]),
    );
  }
}
