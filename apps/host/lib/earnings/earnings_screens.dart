import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import '../soft_entrance.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

/// Money held, paid and on its way, plus every escrow row.
class EarningsScreen extends StatefulWidget {
  const EarningsScreen({super.key});

  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  final _rows = <Map<String, dynamic>>[];
  String? _cursor;
  bool _more = true;
  bool _loadingMore = false;

  ApiClient get _api => context.read<Session>().api;

  Future<Map<String, dynamic>> _load() async {
    _rows.clear();
    _cursor = null;
    _more = true;
    final summary = (await _api.get('/host/earnings/summary') as Map)
        .cast<String, dynamic>();
    await _loadMore();
    return summary;
  }

  Future<void> _loadMore() async {
    if (!_more || _loadingMore) return;
    _loadingMore = true;
    try {
      final page = PageResult.parse(
          await _api.get('/host/earnings/ledger',
              query: {if (_cursor != null) 'cursor': _cursor}),
          (m) => m);
      _rows.addAll(page.items);
      _cursor = page.nextCursor;
      _more = page.nextCursor != null;
    } finally {
      _loadingMore = false;
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Earnings')),
      body: AsyncView<Map<String, dynamic>>(
        skeleton: const SkeletonList(children: [
          SkeletonStatGrid(),
          SizedBox(height: 8),
          SkeletonText(size: 12, lines: 2),
          SkeletonTitle(),
          SkeletonRepeat(5, Card(
                margin: EdgeInsets.only(bottom: 8),
                child: SkeletonTile(subtitles: 3, trailing: SkeletonText(width: 60)))),
        ]),
        load: _load,
        builder: (context, s, reload) {
          final next = s['next_disbursement'] as Map?;
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.55,
                children: [
                  StatTile(
                      label: 'Held in escrow',
                      value: money(_i(s['funds_in_escrow_minor'])),
                      hint: plural(_i(s['upcoming_stays']), 'stay')),
                  StatTile(
                      label: 'Paid this year',
                      value: money(_i(s['released_ytd_minor']))),
                  StatTile(
                    label: 'Next payout',
                    value: next == null ? '—' : money(_i(next['amount_minor'])),
                    hint: next == null
                        ? null
                        : dateTime(
                            DateTime.parse('${next['eligible_at']}').toLocal()),
                  ),
                  StatTile(
                      label: 'Paid to',
                      value: '${s['payout_account'] ?? 'Not set'}'),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                  'Payouts are automatic: ${s['payout_timing'] ?? '24 hours after check-out'}, if the guest has not reported a problem.',
                  style: const TextStyle(color: Brand.muted, fontSize: 12)),
              const SectionTitle('Statement',
                  padding: EdgeInsets.fromLTRB(0, 20, 0, 8)),
              if (_rows.isEmpty)
                const Text('No stays yet.',
                    style: TextStyle(color: Brand.muted)),
              for (final r in _rows)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text('${r['listing_title']}',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text([
                      '${r['guest_name']} · ${plural(_i(r['nights']), 'night')}',
                      escrowStatusLabel('${r['status']}'),
                      if (r['payout_utr'] != null)
                        'UTR ${r['payout_utr']} · ${r['payout_destination'] ?? ''}',
                      if (r['released_at'] == null &&
                          r['release_eligible_at'] != null)
                        'Due ${dateTime(DateTime.parse('${r['release_eligible_at']}').toLocal())}',
                    ].join('\n')),
                    isThreeLine: true,
                    trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(money(_i(r['net_amount_minor'])),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                          Text('fee ${money(_i(r['commission_minor']))}',
                              style: const TextStyle(
                                  fontSize: 11, color: Brand.muted)),
                        ]),
                  ),
                ),
              if (_more)
                Center(
                  child: TextButton(
                      onPressed: _loadMore,
                      child: Text(_loadingMore ? 'Loading…' : 'Load more')),
                ),
              const SupportEmailCard(),
            ]).softEntrance(context),
          );
        },
      ),
    );
  }
}

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.read<Session>().api;
    return Scaffold(
      appBar: AppBar(title: const Text('Performance')),
      body: AsyncView<Map>(
        skeleton: const SkeletonList(children: [
          SkeletonText(width: 110),
          SizedBox(height: 8),
          SkeletonStatGrid(count: 6),
          SkeletonTitle(padding: EdgeInsets.fromLTRB(0, 24, 0, 12)),
          SkeletonBox(height: 200),
        ]),
        load: () async => await api.get('/host/analytics') as Map,
        builder: (context, a, reload) {
          final months = (a['months'] as List).cast<Map>();
          final maxY = months.fold<int>(
              0,
              (m, e) =>
                  _i(e['revenue_minor']) > m ? _i(e['revenue_minor']) : m);
          final byListing = (a['by_listing'] as List).cast<Map>();
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              const Text('Last 12 months',
                  style: TextStyle(color: Brand.muted)),
              const SizedBox(height: 8),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.55,
                children: [
                  StatTile(
                      label: 'Your earnings',
                      value: money(_i(a['revenue_minor'])),
                      hint: plural(_i(a['booking_count']), 'booking')),
                  StatTile(
                      label: 'Occupancy',
                      value: '${a['occupancy_percent']}%',
                      hint:
                          '${a['nights_sold']} of ${a['nights_available']} nights'),
                  StatTile(
                      label: 'Average nightly rate',
                      value: money(_i(a['adr_minor']))),
                  StatTile(
                      label: 'Rating',
                      value: a['rating'] == null ? '—' : '${a['rating']} ★',
                      hint: plural(_i(a['review_count']), 'review')),
                  StatTile(
                      label: 'Response rate',
                      value: a['response_rate_percent'] == null
                          ? '—'
                          : '${a['response_rate_percent']}%'),
                  StatTile(
                      label: 'Cancellations',
                      value: '${a['cancellation_rate_percent']}%'),
                ],
              ),
              const SectionTitle('Earnings by month',
                  padding: EdgeInsets.fromLTRB(0, 24, 0, 12)),
              SizedBox(
                height: 200,
                child: BarChart(BarChartData(
                  maxY: maxY == 0 ? 1 : maxY * 1.15,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, _, rod, __) => BarTooltipItem(
                          money(rod.toY.round()),
                          const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700)),
                    ),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (value, meta) {
                          final i = value.toInt();
                          if (i < 0 || i >= months.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text('${months[i]['label']}'.substring(0, 1),
                                style: const TextStyle(fontSize: 11)),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < months.length; i++)
                      BarChartGroupData(x: i, barRods: [
                        BarChartRodData(
                          toY: _i(months[i]['revenue_minor']).toDouble(),
                          width: 14,
                          color: Brand.green,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4)),
                        ),
                      ]),
                  ],
                )),
              ),
              const SectionTitle('By listing',
                  padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
              for (final l in byListing)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${l['title']}'),
                  subtitle: Text(plural(_i(l['bookings']), 'booking')),
                  trailing: Text(money(_i(l['revenue_minor'])),
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
            ]).softEntrance(context),
          );
        },
      ),
    );
  }
}

class HostReviewsScreen extends StatefulWidget {
  const HostReviewsScreen({super.key});

  @override
  State<HostReviewsScreen> createState() => _HostReviewsScreenState();
}

class _HostReviewsScreenState extends State<HostReviewsScreen> {
  final _key = GlobalKey<AsyncViewState<List<Review>>>();

  @override
  Widget build(BuildContext context) {
    final api = context.read<Session>().api;
    return Scaffold(
      appBar: AppBar(title: const Text('Reviews')),
      body: AsyncView<List<Review>>(
        skeleton: SkeletonList(
          separator: const Divider(height: 28),
          children: List.filled(
              6,
              const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(child: SkeletonText(width: 190)),
                      SkeletonText(width: 80),
                    ]),
                    SkeletonText(width: 80, size: 12),
                    SizedBox(height: 6),
                    SkeletonText(lines: 2),
                  ])),
        ),
        key: _key,
        load: () async =>
            ((await api.get('/host/reviews') as Map)['data'] as List)
                .map((e) => Review((e as Map).cast<String, dynamic>()))
                .toList(),
        builder: (context, reviews, reload) => reviews.isEmpty
            ? const EmptyState(
                icon: Icons.reviews_outlined,
                title: 'No reviews yet',
                message:
                    'Guests can review a stay for 14 days after check-out.')
            : RefreshIndicator(
                onRefresh: reload,
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: reviews.length,
                  separatorBuilder: (_, __) => const Divider(height: 28),
                  itemBuilder: (context, i) {
                    final r = reviews[i];
                    return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                              child: Text(
                                  '${r.author} · ${r.listingTitle ?? ''}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis),
                            ),
                            RatingStars(r.rating),
                          ]),
                          if (r.createdAt != null)
                            Text(dayMonthYear(r.createdAt!),
                                style: const TextStyle(
                                    color: Brand.muted, fontSize: 12)),
                          const SizedBox(height: 6),
                          Text(r.comment),
                          if (r.privateFeedback != null &&
                              r.privateFeedback!.isNotEmpty)
                            Container(
                              margin: const EdgeInsets.only(top: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                  color: Brand.vaultWash,
                                  borderRadius: BorderRadius.circular(10)),
                              child: Text(
                                  'Private note to you: ${r.privateFeedback}',
                                  style: const TextStyle(color: Brand.vault)),
                            ),
                          if (r.hostReply != null)
                            Container(
                              margin: const EdgeInsets.only(top: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                  color: Brand.shell,
                                  borderRadius: BorderRadius.circular(10)),
                              child: Text('Your reply: ${r.hostReply}'),
                            )
                          else
                            TextButton.icon(
                              onPressed: () async {
                                final text = await promptText(
                                    context, 'Reply publicly',
                                    hint:
                                        'Thank the guest or respond to their points (at least 10 characters)',
                                    action: 'Publish',
                                    maxLines: 5,
                                    required: true);
                                if (text == null || text.isEmpty) return;
                                try {
                                  await api.post('/host/reviews/${r.id}/reply',
                                      {'host_reply': text});
                                  reload();
                                } catch (e) {
                                  if (context.mounted) {
                                    showSnack(context, errorText(e),
                                        error: true);
                                  }
                                }
                              },
                              icon: const Icon(Icons.reply_rounded),
                              label: const Text('Reply'),
                            ),
                        ]);
                  },
                ),
              ),
      ),
    );
  }
}
