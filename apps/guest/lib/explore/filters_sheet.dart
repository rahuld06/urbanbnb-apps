import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import 'search_query.dart';

/// Opens the filter panel. Returns true when the guest pressed "Show stays".
/// Works the same whether or not anyone is signed in.
Future<bool> showFiltersSheet(BuildContext context, SearchQuery query,
    {bool showSort = true}) async {
  final changed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _FiltersSheet(query: query, showSort: showSort),
  );
  return changed == true;
}

/// The filter button with a badge showing how many filters are on.
class FiltersButton extends StatelessWidget {
  const FiltersButton(
      {super.key, required this.count, required this.onPressed});
  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        child: IconButton.outlined(
          tooltip: 'Filters',
          onPressed: onPressed,
          icon: const Icon(Icons.tune_rounded),
        ),
      );
}

class _FiltersSheet extends StatefulWidget {
  const _FiltersSheet({required this.query, required this.showSort});
  final SearchQuery query;
  final bool showSort;

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  late final _min =
      TextEditingController(text: widget.query.priceMin?.toString() ?? '');
  late final _max =
      TextEditingController(text: widget.query.priceMax?.toString() ?? '');
  late int? _bedrooms = widget.query.bedrooms;
  late int? _beds = widget.query.beds;
  late int? _bathrooms = widget.query.bathrooms;
  late final Set<String> _amenities = {...widget.query.amenities};
  late bool _instant = widget.query.instantBook;
  late bool _topRated = widget.query.topRated;
  late String _sort = widget.query.sort;

  static const _sorts = {
    'recommended': 'Recommended',
    'price_low': 'Price: low to high',
    'price_high': 'Price: high to low',
    'rating': 'Top rated',
    'newest': 'Newest',
  };

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  int? _rupees(TextEditingController c) {
    final v = int.tryParse(c.text.replaceAll(RegExp(r'[^0-9]'), ''));
    return (v == null || v <= 0) ? null : v;
  }

  void _reset() => setState(() {
        _min.clear();
        _max.clear();
        _bedrooms = null;
        _beds = null;
        _bathrooms = null;
        _amenities.clear();
        _instant = false;
        _topRated = false;
        _sort = 'recommended';
      });

  void _apply() {
    var min = _rupees(_min);
    var max = _rupees(_max);
    if (min != null && max != null && max < min) {
      final t = min;
      min = max;
      max = t;
    }
    widget.query
      ..priceMin = min
      ..priceMax = max
      ..bedrooms = _bedrooms
      ..beds = _beds
      ..bathrooms = _bathrooms
      ..amenities = {..._amenities}
      ..instantBook = _instant
      ..topRated = _topRated
      ..sort = _sort;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final amenities =
        context.read<Session>().meta?.amenities ?? const <Option>[];
    final title = Theme.of(context)
        .textTheme
        .titleMedium
        ?.copyWith(fontWeight: FontWeight.w800);

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
          child: Row(children: [
            Text('Filters',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const Spacer(),
            TextButton(onPressed: _reset, child: const Text('Clear all')),
            IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close)),
          ]),
        ),
        Flexible(
          child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              children: [
                if (widget.showSort) ...[
                  DropdownButtonFormField<String>(
                    initialValue: _sort,
                    decoration: const InputDecoration(labelText: 'Sort by'),
                    items: [
                      for (final e in _sorts.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value))
                    ],
                    onChanged: (v) =>
                        setState(() => _sort = v ?? 'recommended'),
                  ),
                  const SizedBox(height: 20),
                ],
                Text('Price per night', style: title),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _min,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Minimum (₹)', hintText: 'Any'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _max,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Maximum (₹)', hintText: 'Any'),
                    ),
                  ),
                ]),
                const SizedBox(height: 20),
                Text('Rooms and beds', style: title),
                _CountRow(
                    label: 'Bedrooms',
                    value: _bedrooms,
                    onChanged: (v) => setState(() => _bedrooms = v)),
                _CountRow(
                    label: 'Beds',
                    value: _beds,
                    onChanged: (v) => setState(() => _beds = v)),
                _CountRow(
                    label: 'Bathrooms',
                    value: _bathrooms,
                    onChanged: (v) => setState(() => _bathrooms = v)),
                if (amenities.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('Amenities', style: title),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final a in amenities)
                      FilterChip(
                        label: Text(a.label),
                        selected: _amenities.contains(a.value),
                        onSelected: (on) => setState(() => on
                            ? _amenities.add(a.value)
                            : _amenities.remove(a.value)),
                      ),
                  ]),
                ],
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Instant book'),
                  subtitle: const Text(
                      'Confirmed straight away, no waiting for the host'),
                  value: _instant,
                  onChanged: (v) => setState(() => _instant = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Rated 4.5 and up'),
                  value: _topRated,
                  onChanged: (v) => setState(() => _topRated = v),
                ),
              ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: _apply, child: const Text('Show stays')),
            ),
          ),
        ),
      ]),
    );
  }
}

/// "Any, 1+, 2+ …" stepper, as on the website's selects.
class _CountRow extends StatelessWidget {
  const _CountRow(
      {required this.label, required this.value, required this.onChanged});
  final String label;
  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
          IconButton.outlined(
            visualDensity: VisualDensity.compact,
            onPressed: value == null
                ? null
                : () => onChanged(value! <= 1 ? null : value! - 1),
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 48,
            child: Text(value == null ? 'Any' : '$value+',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          IconButton.outlined(
            visualDensity: VisualDensity.compact,
            onPressed:
                (value ?? 0) >= 10 ? null : () => onChanged((value ?? 0) + 1),
            icon: const Icon(Icons.add),
          ),
        ]),
      );
}
