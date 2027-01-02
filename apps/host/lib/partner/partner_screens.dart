import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import '../referrals/refer_screens.dart';

/// What a freelancer partner sees instead of the host tabs: Refer & Earn, and
/// Earnings / Payouts. Nothing about listings or bookings.
class PartnerShell extends StatefulWidget {
  const PartnerShell({super.key});

  @override
  State<PartnerShell> createState() => _PartnerShellState();
}

class _PartnerShellState extends State<PartnerShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final session = context.read<Session>();
    void go(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

    return Scaffold(
      appBar: AppBar(
        title: Text(_tab == 0 ? 'Refer & Earn' : 'Earnings / Payouts'),
        actions: [
          IconButton(tooltip: 'Help', onPressed: () => go(const HelpScreen()), icon: const Icon(Icons.help_outline)),
          PopupMenuButton<String>(
            onSelected: (v) async {
              switch (v) {
                case 'profile':
                  go(const EditProfileScreen());
                case 'notifications':
                  go(const NotificationsScreen());
                case 'close':
                  go(const DeactivateAccountScreen());
                case 'out':
                  await session.logout();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'profile', child: Text('Your profile')),
              PopupMenuItem(value: 'notifications', child: Text('Notifications')),
              PopupMenuItem(value: 'close', child: Text('Close account')),
              PopupMenuItem(value: 'out', child: Text('Sign out')),
            ],
          ),
        ],
      ),
      body: AsyncView<Map>(
        skeleton: SkeletonList(children: [
          const Card(child: SkeletonTile(trailing: SkeletonChip())),
          const SizedBox(height: 12),
          ...(_tab == 0 ? referAndEarnSkeleton : _payoutsSkeleton),
        ]),
        load: () async => await session.api.get('/partner/dashboard') as Map,
        builder: (context, d, reload) => RefreshIndicator(
          onRefresh: reload,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            _StatusCard(status: '${d['status']}', label: '${d['status_label']}'),
            const SizedBox(height: 12),
            ...(_tab == 0 ? referAndEarn(context, d) : _payouts(d)),
            const SizedBox(height: 16),
            const SupportEmailCard(),
          ]),
        ),
      ),
      bottomNavigationBar: SoftNavBar(
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.card_giftcard_rounded), label: 'Refer & Earn'),
            NavigationDestination(icon: Icon(Icons.payments_outlined), label: 'Earnings / Payouts'),
          ],
        ),
      ),
    );
  }

  static const _payoutsSkeleton = <Widget>[
    SkeletonStat(),
    Row(children: [Expanded(child: SkeletonStat()), SizedBox(width: 8), Expanded(child: SkeletonStat())]),
    SizedBox(height: 12),
    SkeletonText(width: 240),
    SkeletonTitle(),
    Card(margin: EdgeInsets.only(bottom: 8), child: SkeletonTile(trailing: SkeletonText(width: 60))),
    Card(margin: EdgeInsets.only(bottom: 8), child: SkeletonTile(trailing: SkeletonText(width: 60))),
  ];

  List<Widget> _payouts(Map d) {
    final rewards = (d['referrals'] as List? ?? const []).cast<Map>().where((r) => r['status'] == 'rewarded').toList();
    return [
      StatTile(label: 'Total earned', value: rupees(d['total_earned_inr'])),
      Row(children: [
        Expanded(child: StatTile(label: 'Paid', value: rupees(d['paid_inr']))),
        const SizedBox(width: 8),
        Expanded(child: StatTile(label: 'To be paid', value: rupees(d['balance_inr']))),
      ]),
      const SizedBox(height: 12),
      Text('We pay to: ${d['payout_account'] ?? 'no account on file yet. Write to us to add one.'}'),
      const SectionTitle('Rewards', padding: EdgeInsets.fromLTRB(0, 20, 0, 8)),
      if (rewards.isEmpty)
        Text('No earnings yet. Each reward appears here with its bank reference.',
            style: TextStyle(color: context.muted)),
      for (final r in rewards)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text('${r['host']}'),
            subtitle: Text(r['paid_at'] == null
                ? 'Waiting to be paid'
                : 'Paid ${dayMonthYear(DateTime.parse('${r['paid_at']}').toLocal())} · ${r['payout_reference']}'),
            trailing: Text(rupees(r['reward_inr']), style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ),
    ];
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status, required this.label});
  final String status;
  final String label;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          title: const Text('Partner account'),
          subtitle: switch (status) {
            'approved' => null,
            'suspended' => const Text('Your code does not work for now. Write to us and we will look into it with you.'),
            _ => const Text('We are checking your details. Your code appears here once you are approved.'),
          },
          trailing: StatusChip(label, tone: switch (status) {
            'approved' => ChipTone.good,
            'suspended' => ChipTone.bad,
            _ => ChipTone.warn,
          }),
        ),
      );
}

/// Freelancer partner sign-up: prove the mobile number by SMS, then the details.
class PartnerSignUpScreen extends StatefulWidget {
  const PartnerSignUpScreen({super.key});

  @override
  State<PartnerSignUpScreen> createState() => _PartnerSignUpScreenState();
}

class _PartnerSignUpScreenState extends State<PartnerSignUpScreen> {
  late final Account? _account = context.read<Session>().account;
  late final _name = TextEditingController(text: _account?.name);
  late final _email = TextEditingController(text: _account?.needsEmail == true ? '' : _account?.email);
  final _area = TextEditingController();
  final _pan = TextEditingController();
  final _holder = TextEditingController();
  final _number = TextEditingController();
  final _number2 = TextEditingController();
  final _ifsc = TextEditingController();
  final _vpa = TextEditingController();
  String _method = 'bank_account';
  String? _idToken;
  ApiException? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _area, _pan, _holder, _number, _number2, _ifsc, _vpa]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _verify() => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PhoneLoginScreen(
            title: 'Verify your mobile number',
            initialNumber: _account?.phone,
            onIdToken: (t) async => setState(() => _idToken = t),
          ),
        ),
      );

  Future<void> _submit() async {
    setState(() => _error = null);
    try {
      await context.read<Session>().registerPartner({
        'id_token': _idToken,
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        'service_area': _area.text.trim(),
        'pan': _pan.text.trim().toUpperCase(),
        'payout_method': _method,
        'account_holder': _holder.text.trim(),
        if (_method == 'bank_account') ...{
          'account_number': _number.text.trim(),
          'account_number_confirmation': _number2.text.trim(),
          'ifsc': _ifsc.text.trim().toUpperCase(),
        } else
          'vpa': _vpa.text.trim(),
      });
      // The root now shows the partner tabs.
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Widget _field(TextEditingController c, String label, String name, {TextInputType? type, bool caps = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          keyboardType: type,
          textCapitalization: caps ? TextCapitalization.characters : TextCapitalization.none,
          decoration: InputDecoration(labelText: label, errorText: _error?.field(name), errorMaxLines: 3),
        ),
      );

  @override
  Widget build(BuildContext context) {
    // Problems with no field of their own on this form (the number, the SMS proof, the connection).
    final general = _error == null
        ? null
        : _error!.field('phone') ?? _error!.field('id_token') ?? (_error!.fieldErrors.isEmpty ? _error!.message : null);
    return Scaffold(
      appBar: AppBar(title: const Text('Become a partner')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        const Text('Bring homestay owners to UrbanBnB and earn a reward for each one we verify with a first listing '
            'approved. We check your details before your code starts working.'),
        const SizedBox(height: 20),
        if (!SocialAuth.available)
          const Text('SMS codes are not set up in this version of the app. Please sign up at ${AppConfig.partnerPage}.',
              style: TextStyle(color: Brand.danger))
        else if (_idToken == null)
          FilledButton.icon(
            onPressed: _verify,
            icon: const Icon(Icons.sms_outlined),
            label: const Text('Verify your mobile number'),
          )
        else ...[
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.check_circle, color: Brand.greenDeep),
            title: Text('Mobile number verified'),
          ),
          _field(_name, 'Full name', 'name', type: TextInputType.name),
          _field(_email, 'Email', 'email', type: TextInputType.emailAddress),
          _field(_area, 'City or area you work in', 'service_area'),
          _field(_pan, 'PAN', 'pan', caps: true),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'bank_account', label: Text('Bank account')),
              ButtonSegment(value: 'vpa', label: Text('UPI')),
            ],
            selected: {_method},
            onSelectionChanged: (s) => setState(() => _method = s.first),
          ),
          const SizedBox(height: 12),
          _field(_holder, 'Name on the account', 'account_holder'),
          if (_method == 'bank_account') ...[
            _field(_number, 'Account number', 'account_number', type: TextInputType.number),
            _field(_number2, 'Re-enter account number', 'account_number_confirmation', type: TextInputType.number),
            _field(_ifsc, 'IFSC', 'ifsc', caps: true),
          ] else
            _field(_vpa, 'UPI ID', 'vpa', type: TextInputType.emailAddress),
          if (general != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(general, style: const TextStyle(color: Brand.danger)),
            ),
          BusyButton(label: 'Send for review', onPressed: _submit),
        ],
        const SizedBox(height: 20),
        const SupportEmailCard(),
      ]),
    );
  }
}
