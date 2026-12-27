import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

class _Night {
  _Night(this.raw);
  final Map<String, dynamic> raw;
  String get date => '${raw['date']}';
  String get source => '${raw['source']}';
  String? get guestName => raw['guest_name']?.toString();
  String? get label => raw['label']?.toString();
  String? get bookingReference => raw['booking_reference']?.toString();
  bool get editable => raw['editable'] == true;

  Color get color => switch (source) {
        'booking' => Brand.green,
        'manual' => const Color(0xFF4338CA),
        'ical' => const Color(0xFF0EA5E9),
        _ => const Color(0xFF9CA3AF), // host_block, preparation
      };

  String get describe => switch (source) {
        'booking' => 'Booked${guestName != null ? ' · $guestName' : ''}${bookingReference != null ? ' ($bookingReference)' : ''}',
        'manual' => 'Reserved for ${guestName ?? 'a guest'}${label != null ? ' · $label' : ''}',
        'ical' => 'Blocked by an imported calendar',
        'preparation' => 'Preparation day',
        _ => 'Blocked by you',
      };
}

/// Month calendar for one listing: see bookings, block and open nights, add offline reservations.
class ListingCalendarScreen extends StatefulWidget {
  const ListingCalendarScreen({super.key, required this.listingId, required this.title});
  final String listingId;
  final String title;

  @override
  State<ListingCalendarScreen> createState() => _ListingCalendarScreenState();
}

class _ListingCalendarScreenState extends State<ListingCalendarScreen> {
  final Map<String, _Night> _nights = {};
  DateTime _focused = DateTime.now();
  DateTime? _rangeStart;
  DateTime? _rangeEnd;
  bool _loading = true;
  String? _exportUrl;
  final Set<String> _loadedMonths = {};

  ApiClient get _api => context.read<Session>().api;

  @override
  void initState() {
    super.initState();
    _loadFrom(DateTime(_focused.year, _focused.month), force: true);
  }

  Future<void> _loadFrom(DateTime month, {bool force = false}) async {
    final key = '${month.year}-${month.month}';
    if (!force && _loadedMonths.contains(key)) return;
    setState(() => _loading = true);
    try {
      final res = (await _api.get('/host/listings/${widget.listingId}/calendar',
          query: {'from': ymd(DateTime(month.year, month.month, 1)), 'months': 3}) as Map);
      if (force) {
        _nights.clear();
        _loadedMonths.clear();
      }
      for (var i = 0; i < 3; i++) {
        final m = DateTime(month.year, month.month + i);
        _loadedMonths.add('${m.year}-${m.month}');
      }
      for (final n in (res['nights'] as List)) {
        final night = _Night((n as Map).cast<String, dynamic>());
        _nights[night.date] = night;
      }
      _exportUrl = res['export_url']?.toString();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reload() => _loadFrom(DateTime(_focused.year, _focused.month), force: true);

  void _draw(Map<String, _Night?> nights) => nights.forEach((date, n) => n == null ? _nights.remove(date) : _nights[date] = n);

  /// [changes] shows at once (null is an open night) and is undone if the server refuses.
  Future<void> _post(String action, Map<String, dynamic> body, {Map<String, _Night?> changes = const {}}) async {
    final before = {for (final date in changes.keys) date: _nights[date]};
    setState(() => _draw(changes));
    try {
      final res = await _api.post('/host/listings/${widget.listingId}/calendar/$action', body) as Map;
      if (mounted) showSnack(context, '${res['message'] ?? 'Done.'}');
      setState(() => _rangeStart = _rangeEnd = null);
      await _reload();
    } catch (e) {
      if (!mounted) return;
      setState(() => _draw(before));
      showSnack(context, errorText(e), error: true);
    }
  }

  Future<void> _actOnSelection() async {
    final start = _rangeStart;
    if (start == null) return;
    final end = _rangeEnd ?? start;
    final single = _rangeEnd == null;
    final night = single ? _nights[ymd(start)] : null;
    final label = single ? weekdayDate(start) : dateRange(start, end);

    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)), subtitle: night != null ? Text(night.describe) : null),
          if (night == null || !single)
            ListTile(
              leading: const Icon(Icons.block_rounded),
              title: Text(single ? 'Block this night' : 'Block these nights'),
              onTap: () => Navigator.pop(c, 'block'),
            ),
          if ((night?.editable ?? false) || !single)
            ListTile(
              leading: const Icon(Icons.lock_open_rounded),
              title: Text(single ? 'Open this night' : 'Open nights I blocked'),
              onTap: () => Navigator.pop(c, 'unblock'),
            ),
          if (night == null && !single)
            ListTile(
              leading: const Icon(Icons.person_add_alt_rounded),
              title: const Text('Reserve for a guest (booked elsewhere)'),
              subtitle: const Text('Arrival to departure; the departure night stays open'),
              onTap: () => Navigator.pop(c, 'reserve'),
            ),
          if (night?.source == 'booking')
            const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Paid bookings can only be changed from the booking itself.'),
            ),
        ]),
      ),
    );

    final dates = [
      for (var d = start; !d.isAfter(end); d = DateTime(d.year, d.month, d.day + 1)) ymd(d),
    ];
    switch (action) {
      case 'block':
        await _post('block', {'from': ymd(start), 'to': ymd(end)}, changes: {
          for (final d in dates)
            if (_nights[d] == null) d: _Night({'date': d, 'source': 'host_block', 'editable': true}),
        });
      case 'unblock':
        await _post('unblock', {'from': ymd(start), 'to': ymd(end)}, changes: {
          for (final d in dates)
            // Your own reservations stay on screen until the server has released them.
            if (_nights[d]?.editable == true && _nights[d]?.source != 'manual') d: null,
        });
      case 'reserve':
        if (!mounted) return;
        final name = await promptText(context, 'Guest name', hint: 'Who is staying?', action: 'Reserve', maxLines: 1, required: true);
        if (name != null && name.isNotEmpty) {
          await _post('reserve', {'from': ymd(start), 'to': ymd(end), 'guest_name': name});
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, overflow: TextOverflow.ellipsis),
        actions: [
          if (_exportUrl != null)
            IconButton(
              tooltip: 'Copy calendar link for other platforms',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: _exportUrl!));
                showSnack(context, 'Calendar link copied. Paste it into Airbnb, Booking.com or Google Calendar.');
              },
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(children: [
          if (_loading) const LinearProgressIndicator(),
          TableCalendar<void>(
            firstDay: DateTime(today.year, today.month - 1, 1),
            lastDay: DateTime(today.year + 1, today.month + 6, 0),
            focusedDay: _focused,
            startingDayOfWeek: StartingDayOfWeek.monday,
            headerStyle: const HeaderStyle(formatButtonVisible: false, titleCentered: true),
            rangeStartDay: _rangeStart,
            rangeEndDay: _rangeEnd,
            rangeSelectionMode: RangeSelectionMode.toggledOn,
            onRangeSelected: (start, end, focused) {
              setState(() {
                _rangeStart = start;
                _rangeEnd = end;
                _focused = focused;
              });
              if (start != null && end == null) {
                // A single tap acts straight away on that night; a second tap makes a range.
              }
            },
            onPageChanged: (f) {
              _focused = f;
              _loadFrom(DateTime(f.year, f.month));
            },
            enabledDayPredicate: (d) => !d.isBefore(DateTime(today.year, today.month, today.day)),
            calendarBuilders: CalendarBuilders(
              defaultBuilder: (context, day, _) => _cell(day),
              disabledBuilder: (context, day, _) => _cell(day, faded: true),
              todayBuilder: (context, day, _) => _cell(day, today: true),
            ),
            calendarStyle: const CalendarStyle(
              rangeHighlightColor: Brand.wash,
              rangeStartDecoration: BoxDecoration(color: Brand.forest, shape: BoxShape.circle),
              rangeEndDecoration: BoxDecoration(color: Brand.forest, shape: BoxShape.circle),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                _rangeStart == null
                    ? 'Tap a date, or tap two dates for a range.'
                    : (_rangeEnd == null ? 'Selected ${weekdayDate(_rangeStart!)}' : 'Selected ${dateRange(_rangeStart!, _rangeEnd!)}'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _rangeStart == null ? null : _actOnSelection,
                    child: const Text('Choose action'),
                  ),
                ),
                const SizedBox(width: 8),
                if (_rangeStart != null)
                  OutlinedButton(onPressed: () => setState(() => _rangeStart = _rangeEnd = null), child: const Text('Clear')),
              ]),
              const SizedBox(height: 16),
              const Wrap(spacing: 16, runSpacing: 8, children: [
                _Legend(color: Brand.green, label: 'Booked'),
                _Legend(color: Color(0xFF4338CA), label: 'Your reservation'),
                _Legend(color: Color(0xFF9CA3AF), label: 'Blocked'),
                _Legend(color: Color(0xFF0EA5E9), label: 'Other platform'),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _cell(DateTime day, {bool faded = false, bool today = false}) {
    final n = _nights[ymd(day)];
    return Container(
      margin: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: n?.color.withValues(alpha: faded ? 0.25 : 0.85),
        shape: BoxShape.circle,
        border: today ? Border.all(color: Brand.forest, width: 2) : null,
      ),
      alignment: Alignment.center,
      child: Text(
        '${day.day}',
        style: TextStyle(
          color: n != null ? Colors.white : (faded ? Colors.grey : null),
          fontWeight: n != null ? FontWeight.w700 : null,
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        CircleAvatar(radius: 6, backgroundColor: color),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ]);
}

/// Calendar sync with Airbnb, Booking.com and others (iCal import/export).
class CalendarSyncScreen extends StatefulWidget {
  const CalendarSyncScreen({super.key});

  @override
  State<CalendarSyncScreen> createState() => _CalendarSyncScreenState();
}

class _CalendarSyncScreenState extends State<CalendarSyncScreen> {
  final _key = GlobalKey<AsyncViewState<List<Map>>>();

  ApiClient get _api => context.read<Session>().api;

  Future<void> _add(String listingId) async {
    final name = TextEditingController();
    final url = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Import a calendar'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name, e.g. Airbnb')),
          const SizedBox(height: 12),
          TextField(controller: url, decoration: const InputDecoration(labelText: 'Calendar link (.ics)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Connect')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final res = await _api.post('/host/listings/$listingId/calendar-feeds', {'name': name.text.trim(), 'url': url.text.trim()}) as Map;
      if (mounted) showSnack(context, '${res['message'] ?? 'Connected.'}');
      _key.currentState?.reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  /// Shows at once, and goes back if the server refuses.
  Future<void> _setInterval(Map feed, int minutes) async {
    final before = feed['sync_interval_minutes'];
    setState(() => feed['sync_interval_minutes'] = minutes);
    try {
      await _api.patch('/host/calendar-feeds/${feed['id']}', {'sync_interval_minutes': minutes});
    } catch (e) {
      if (!mounted) return;
      setState(() => feed['sync_interval_minutes'] = before);
      showSnack(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Calendar sync')),
      body: AsyncView<List<Map>>(
        skeleton: const SkeletonList(children: [
          SkeletonText(lines: 3),
          SizedBox(height: 12),
          SkeletonRepeat(3, Card(
              margin: EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SkeletonText(width: 170),
                  SizedBox(height: 48, child: Center(widthFactor: 1, child: SkeletonText(width: 230))),
                  SkeletonTile(leading: 24, contentPadding: EdgeInsets.zero),
                ]),
              ),
            )),
        ]),
        key: _key,
        load: () async => ((await _api.get('/host/calendar-feeds') as Map)['data'] as List).cast<Map>(),
        builder: (context, listings, reload) => listings.isEmpty
            ? const EmptyState(icon: Icons.sync_rounded, title: 'No listings yet')
            : RefreshIndicator(
                onRefresh: reload,
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  const Text(
                    'Keep UrbanBnB and other sites in step. Paste each site\'s calendar link here to block nights booked there, '
                    'and give them your UrbanBnB link so they block nights booked here.',
                    style: TextStyle(color: Brand.muted),
                  ),
                  const SizedBox(height: 12),
                  for (final l in listings)
                    Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${l['title']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                          if (l['export_url'] != null)
                            TextButton.icon(
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: '${l['export_url']}'));
                                showSnack(context, 'Your UrbanBnB calendar link is copied.');
                              },
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              label: const Text('Copy my UrbanBnB calendar link'),
                            ),
                          for (final f in (l['feeds'] as List).cast<Map>())
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(f['last_error'] != null ? Icons.sync_problem_rounded : Icons.sync_rounded,
                                  color: f['last_error'] != null ? Brand.danger : Brand.greenDeep),
                              title: Text('${f['name']}'),
                              subtitle: Text(f['last_error'] != null
                                  ? 'Last sync failed: ${f['last_error']}'
                                  : (f['last_synced_at'] != null
                                      ? 'Synced ${relative(DateTime.tryParse('${f['last_synced_at']}')?.toLocal())} · every ${f['sync_interval_minutes']} min'
                                      : 'Not synced yet')),
                              trailing: PopupMenuButton<String>(
                                onSelected: (v) async {
                                  try {
                                    if (v == 'sync') {
                                      final r = await _api.post('/host/calendar-feeds/${f['id']}/sync') as Map;
                                      if (context.mounted) showSnack(context, '${r['message'] ?? 'Synced.'}');
                                    } else if (v == 'delete') {
                                      if (!await confirm(context, 'Disconnect ${f['name']}?',
                                          'Nights it blocked are opened again.', yes: 'Disconnect', destructive: true)) {
                                        return;
                                      }
                                      await _api.delete('/host/calendar-feeds/${f['id']}');
                                    } else {
                                      await _setInterval(f, int.parse(v));
                                      return;
                                    }
                                    reload();
                                  } catch (e) {
                                    if (context.mounted) showSnack(context, errorText(e), error: true);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(value: 'sync', child: Text('Sync now')),
                                  PopupMenuItem(value: '15', child: Text('Every 15 minutes')),
                                  PopupMenuItem(value: '60', child: Text('Every hour')),
                                  PopupMenuItem(value: '360', child: Text('Every 6 hours')),
                                  PopupMenuItem(value: 'delete', child: Text('Disconnect')),
                                ],
                              ),
                            ),
                          if ((l['feeds'] as List).length < 5)
                            TextButton.icon(
                              onPressed: () => _add('${l['listing_id']}'),
                              icon: const Icon(Icons.add_link_rounded),
                              label: const Text('Import a calendar'),
                            ),
                        ]),
                      ),
                    ),
                ]),
              ),
      ),
    );
  }
}
