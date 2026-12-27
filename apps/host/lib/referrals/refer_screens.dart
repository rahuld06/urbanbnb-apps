import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

/// Rupees from the API (500, 1000.0) as ₹500.
String rupees(dynamic v) => money(((v is num ? v : num.tryParse('$v') ?? 0) * 100).round());

/// "Refer a Host" for hosts. Partners see the same content in their own shell.
class ReferHostScreen extends StatelessWidget {
  const ReferHostScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.read<Session>().api;
    return Scaffold(
      appBar: AppBar(title: const Text('Refer a Host')),
      body: AsyncView<Map>(
        skeleton: const SkeletonList(children: referAndEarnSkeleton),
        load: () async => await api.get('/host/referrals') as Map,
        builder: (context, d, reload) => RefreshIndicator(
          onRefresh: reload,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            ...referAndEarn(context, d),
            const SizedBox(height: 16),
            const SupportEmailCard(),
          ]),
        ),
      ),
    );
  }
}

/// The same shape as [referAndEarn], shown while it loads.
const referAndEarnSkeleton = <Widget>[
  SkeletonText(lines: 3),
  SizedBox(height: 12),
  Card(
    child: Padding(
      padding: EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SkeletonText(width: 130),
        SizedBox(height: 48, child: Center(widthFactor: 1, child: SkeletonText(width: 170, size: 26, lineHeight: 1.2))),
        SkeletonText(width: 230, size: 13),
        SizedBox(height: 12),
        Row(children: [
          Expanded(child: SkeletonBox.button()),
          SizedBox(width: 8),
          Expanded(child: SkeletonBox.button()),
        ]),
      ]),
    ),
  ),
  SizedBox(height: 8),
  Row(children: [Expanded(child: SkeletonStat()), SizedBox(width: 8), Expanded(child: SkeletonStat())]),
  SkeletonStat(),
  SkeletonTitle(),
  Card(margin: EdgeInsets.only(bottom: 8), child: SkeletonTile(trailing: SkeletonChip())),
  Card(margin: EdgeInsets.only(bottom: 8), child: SkeletonTile(trailing: SkeletonChip())),
];

/// Code, share buttons, counts and the hosts they brought in.
List<Widget> referAndEarn(BuildContext context, Map d) {
  final code = d['code']?.toString();
  final link = d['share_url']?.toString();
  final counts = (d['counts'] as Map?) ?? const {};
  final referrals = (d['referrals'] as List? ?? const []).cast<Map>();

  Future<void> copy(String text, String done) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) showSnack(context, done);
  }

  return [
    if (code != null) ...[
      Text('Earn ${rupees(d['reward_inr'])} for each host you bring in, once we have verified them, approved their '
          'first listing and confirmed the reward.'),
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Your referral code', style: TextStyle(color: Brand.muted)),
            Row(children: [
              Expanded(
                child: Text(code, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
              ),
              IconButton(
                tooltip: 'Copy code',
                onPressed: () => copy(code, 'Code copied.'),
                icon: const Icon(Icons.copy_rounded),
              ),
            ]),
            Text('$link', style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => copy('$link', 'Link copied.'),
                  icon: const Icon(Icons.link_rounded),
                  label: const Text('Copy link'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => SharePlus.instance.share(
                      ShareParams(text: 'List your homestay on UrbanBnB with my referral code $code: $link')),
                  icon: const Icon(Icons.share_rounded),
                  label: const Text('Share'),
                ),
              ),
            ]),
          ]),
        ),
      ),
    ],
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: StatTile(label: 'Pending', value: '${counts['pending'] ?? 0}')),
      const SizedBox(width: 8),
      Expanded(child: StatTile(label: 'Rewarded', value: '${counts['rewarded'] ?? 0}')),
    ]),
    StatTile(label: 'Total earned', value: rupees(d['total_earned_inr'])),
    const SectionTitle('Hosts you referred', padding: EdgeInsets.fromLTRB(0, 20, 0, 8)),
    if (referrals.isEmpty)
      const Text('Nobody has signed up with your code yet.', style: TextStyle(color: Brand.muted)),
    for (final r in referrals)
      Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          title: Text('${r['host']}'),
          subtitle: Text('${rupees(r['reward_inr'])} · joined ${dayMonthYear(DateTime.parse('${r['joined_at']}').toLocal())}'),
          trailing: switch ('${r['status']}') {
            'rewarded' => const StatusChip('Rewarded', tone: ChipTone.good),
            'rejected' => const StatusChip('Rejected', tone: ChipTone.bad),
            _ => const StatusChip('Pending', tone: ChipTone.warn),
          },
        ),
      ),
  ];
}
