import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import '../partner/partner_screens.dart';
import '../referrals/referral_code_field.dart';
import '../referrals/saved_referral.dart';
import 'legal_details_screen.dart';
import 'verify_contacts.dart';

/// Signed in, but not a host yet: the application form.
class ApplyScreen extends StatefulWidget {
  const ApplyScreen({super.key});

  @override
  State<ApplyScreen> createState() => _ApplyScreenState();
}

class _ApplyScreenState extends State<ApplyScreen> {
  final _name = TextEditingController();
  final _bio = TextEditingController();
  final _gstin = TextEditingController();
  final _phone = TextEditingController();
  final _referral = TextEditingController();
  ApiException? _error;

  @override
  Widget build(BuildContext context) {
    final session = context.read<Session>();
    // Phone sign-ups already gave a number; Google and email sign-ups add one here.
    final needsPhone = (session.account?.phone ?? '').isEmpty;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Become a host'),
        actions: [
          TextButton(
            onPressed: () async {
              await SocialAuth.signOut();
              await session.logout();
            },
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text('Hi ${session.account?.name.split(' ').first ?? ''}, let\'s set you up',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const Text('Tell guests who they will be staying with. After this you will upload your ID and add the bank '
            'account your payouts go to. Our team checks everything, usually within a day.'),
        const SizedBox(height: 20),
        TextField(
          controller: _name,
          decoration: InputDecoration(
            labelText: 'Host name guests will see',
            hintText: 'e.g. Daphi, or Pine Hollow Stays',
            errorText: _error?.field('display_name'),
          ),
        ),
        if (needsPhone) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'Mobile number',
              prefixText: '+91 ',
              helperText: 'So guests and our team can reach you about bookings.',
              errorText: _error?.field('phone'),
            ),
          ),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: _bio,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(labelText: 'About you (optional)', alignLabelWithHint: true),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _gstin,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: 'GSTIN (optional)',
            helperText: 'Only if your homestay is GST-registered.',
            errorText: _error?.field('gstin'),
          ),
        ),
        const SizedBox(height: 12),
        ReferralCodeField(controller: _referral, errorText: _error?.field('referral_code')),
        if (_error != null && _error!.fieldErrors.isEmpty)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!.message, style: const TextStyle(color: Brand.danger))),
        const SizedBox(height: 24),
        BusyButton(
          label: 'Send application',
          onPressed: () async {
            setState(() => _error = null);
            try {
              await session.api.post('/host/register', {
                'display_name': _name.text.trim(),
                if (_bio.text.trim().isNotEmpty) 'bio': _bio.text.trim(),
                if (_gstin.text.trim().isNotEmpty) 'gstin': _gstin.text.trim().toUpperCase(),
                if (needsPhone) 'phone': _phone.text.trim(),
                if (_referral.text.trim().isNotEmpty) 'referral_code': _referral.text.trim(),
              });
              await SavedReferral.clear();
              // The old token only allowed guest actions; get one that includes hosting.
              await session.refreshToken();
            } on ApiException catch (e) {
              setState(() => _error = e);
            }
          },
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () =>
              Navigator.push(context, MaterialPageRoute(builder: (_) => const PartnerSignUpScreen())),
          child: const Text('No place to list? Become a freelancer partner'),
        ),
      ]),
    );
  }
}

/// Applied but not yet approved: status, documents and payout account.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _key = GlobalKey<AsyncViewState<_OnboardingData>>();

  Future<_OnboardingData> _load() async {
    final api = context.read<Session>().api;
    final results = await Future.wait([
      api.get('/host/profile'),
      api.get('/host/verification'),
      api.get('/host/payouts/bank-account'),
      api.get('/host/legal-details'),
    ]);
    return _OnboardingData(
      (results[0] as Map).cast<String, dynamic>(),
      (results[1] as Map).cast<String, dynamic>(),
      (results[2] as Map).cast<String, dynamic>(),
      (results[3] as Map).cast<String, dynamic>(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.read<Session>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your host application'),
        actions: [
          IconButton(
            tooltip: 'Help',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpScreen())),
            icon: const Icon(Icons.help_outline),
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'out') {
                await SocialAuth.signOut();
                await session.logout();
              }
            },
            itemBuilder: (_) => const [PopupMenuItem(value: 'out', child: Text('Sign out'))],
          ),
        ],
      ),
      body: AsyncView<_OnboardingData>(
        skeleton: const SkeletonList(children: [
          Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SkeletonText(width: 130, size: 18),
                SizedBox(height: 6),
                SkeletonText(lines: 3),
              ]),
            ),
          ),
          SkeletonTitle(),
          Card(child: SkeletonTile(leading: 24, subtitles: 2)),
          SkeletonTitle(),
          SkeletonRepeat(3, _DocTileSkeleton()),
        ]),
        key: _key,
        load: _load,
        builder: (context, d, reload) {
          final status = '${d.profile['status']}';
          final docs = (d.kyc['documents'] as List).cast<Map>();
          final payoutState = '${d.payout['verification']}';
          final legalMissing = (d.legal['missing'] as List).cast<String>();
          final contactsMissing = ((d.legal['contacts_missing'] as List?) ?? const []).cast<String>();
          return RefreshIndicator(
            onRefresh: () async {
              await reload();
              await session.refreshAccount(silent: true);
            },
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Card(
                color: status == 'rejected' ? const Color(0xFFFDF3F1) : Brand.vaultWash,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(status == 'rejected' ? 'Changes needed' : 'Under review',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                    const SizedBox(height: 6),
                    Text(status == 'rejected'
                        ? (d.profile['rejection_reason']?.toString() ?? 'Please check your documents and try again.')
                        : 'Finish the three steps below. We review applications within a day and email you the result. '
                            'Pull down to refresh.'),
                  ]),
                ),
              ),
              VerifyContactsCard(missing: contactsMissing, onDone: reload),
              if (contactsMissing.isEmpty) const AddPhoneCard(),
              const SectionTitle('1. Tax and legal details', padding: EdgeInsets.fromLTRB(0, 20, 0, 8)),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('PAN, photo ID, property address and location, host agreement'),
                  subtitle: Text(legalMissing.isEmpty ? 'Done' : 'Still needed: ${legalMissing.join(', ')}'),
                  trailing: legalMissing.isEmpty
                      ? const Icon(Icons.check_circle, color: Brand.greenDeep)
                      : const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalDetailsScreen()));
                    reload();
                  },
                ),
              ),
              const SectionTitle('2. Verify your identity and property', padding: EdgeInsets.fromLTRB(0, 20, 0, 8)),
              if (contactsMissing.isNotEmpty)
                const Text('Verify your mobile number and Gmail first.', style: TextStyle(color: Brand.muted))
              else
                for (final doc in docs) _DocTile(doc: doc.cast<String, dynamic>(), onChanged: reload),
              const SectionTitle('3. Where your payouts go', padding: EdgeInsets.fromLTRB(0, 20, 0, 8)),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.account_balance_outlined),
                  title: Text(d.payout['label']?.toString() ?? 'Add your bank account or UPI'),
                  subtitle: Text(switch (payoutState) {
                    'verified' => 'Verified',
                    'pending' => 'Saved. Our team checks it before your first payout',
                    'name_mismatch' => 'The account name does not match — our team will review it',
                    _ => 'Needed before your listing can go live',
                  }),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => const PayoutAccountScreen()));
                    reload();
                  },
                ),
              ),
              const SizedBox(height: 16),
              const SupportEmailCard(),
              const SizedBox(height: 24),
            ]),
          );
        },
      ),
    );
  }
}

class _OnboardingData {
  _OnboardingData(this.profile, this.kyc, this.payout, this.legal);
  final Map<String, dynamic> profile;
  final Map<String, dynamic> kyc;
  final Map<String, dynamic> payout;
  final Map<String, dynamic> legal;
}

/// The same shape as [_DocTile], shown while the documents load.
class _DocTileSkeleton extends StatelessWidget {
  const _DocTileSkeleton();

  @override
  Widget build(BuildContext context) => const Card(
        margin: EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: SkeletonText(width: 130)), SkeletonChip()]),
            SizedBox(height: 4),
            SkeletonText(size: 13, lines: 2),
            SizedBox(height: 8),
            Row(children: [
              Flexible(child: SkeletonBox(width: 136, height: 48)),
              SizedBox(width: 8),
              Flexible(child: SkeletonBox(width: 110, height: 48)),
            ]),
          ]),
        ),
      );
}

class _DocTile extends StatelessWidget {
  const _DocTile({required this.doc, required this.onChanged});
  final Map<String, dynamic> doc;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context) {
    final status = doc['status']?.toString();
    final file = doc['document'] is Map ? (doc['document'] as Map).cast<String, dynamic>() : null;
    final (label, tone) = switch (status) {
      'verified' || 'approved' => ('Verified', ChipTone.good),
      'pending' || 'submitted' => ('Uploaded · in review', ChipTone.warn),
      'rejected' => ('Rejected', ChipTone.bad),
      _ => (doc['required'] == true ? 'Required' : 'Optional', ChipTone.neutral),
    };

    // The live photo must be taken now with the front camera, never picked from the gallery.
    final isSelfie = doc['type'] == 'selfie';

    Future<void> upload(ImageSource source) async {
      final api = context.read<Session>().api;
      final picked = await ImagePicker().pickImage(
          source: source,
          imageQuality: 85,
          maxWidth: 2400,
          preferredCameraDevice: isSelfie ? CameraDevice.front : CameraDevice.rear);
      if (picked == null || !context.mounted) return;
      final takenAt = DateTime.now().toUtc().toIso8601String();
      final pos = isSelfie ? await livePhotoPosition(context) : null;
      if (isSelfie && pos == null) return;
      try {
        await api.upload('/host/verification', fields: {
          'type': '${doc['type']}',
          if (doc['side'] != null) 'side': '${doc['side']}',
          if (pos != null) ...{
            'latitude': '${pos.latitude}',
            'longitude': '${pos.longitude}',
            'accuracy': '${pos.accuracy.round()}',
            'captured_at': takenAt,
          },
        }, files: [UploadFile('document', picked.path, filename: picked.name)]);
        if (context.mounted) showSnack(context, 'Uploaded. We will check it shortly.');
        await onChanged();
      } catch (e) {
        if (context.mounted) showSnack(context, errorText(e), error: true);
      }
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${doc['label']}', style: const TextStyle(fontWeight: FontWeight.w700))),
            StatusChip(label, tone: tone),
          ]),
          const SizedBox(height: 4),
          Text('${doc['help'] ?? ''}', style: const TextStyle(color: Brand.muted, fontSize: 13)),
          if (file?['rejection_reason'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('${file!['rejection_reason']}', style: const TextStyle(color: Brand.danger)),
            ),
          if (file != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('${file['file_name']}', style: const TextStyle(fontSize: 12, color: Brand.muted)),
            ),
          if (status != 'verified' && status != 'approved')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 8, children: [
                OutlinedButton.icon(
                  onPressed: () => upload(ImageSource.camera),
                  icon: Icon(isSelfie ? Icons.camera_front_outlined : Icons.photo_camera_outlined),
                  label: Text(isSelfie ? (file == null ? 'Take live photo' : 'Take again') : 'Take photo'),
                ),
                if (!isSelfie)
                  OutlinedButton.icon(
                  onPressed: () => upload(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(file == null ? 'Upload' : 'Replace'),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

/// Bank account or UPI for payouts. Changes pause payouts for a while and are
/// checked by our team, so no password is asked (Google and phone sign-ups have none).
class PayoutAccountScreen extends StatefulWidget {
  const PayoutAccountScreen({super.key});

  @override
  State<PayoutAccountScreen> createState() => _PayoutAccountScreenState();
}

class _PayoutAccountScreenState extends State<PayoutAccountScreen> {
  String _method = 'bank_account';
  final _holder = TextEditingController();
  final _ifsc = TextEditingController();
  final _account = TextEditingController();
  final _account2 = TextEditingController();
  final _vpa = TextEditingController();
  final _bankName = TextEditingController();
  String _accountType = 'savings';
  ApiException? _error;

  @override
  Widget build(BuildContext context) {
    final api = context.read<Session>().api;
    return Scaffold(
      appBar: AppBar(title: const Text('Payout account')),
      body: AsyncView<Map>(
        skeleton: const SkeletonList(padding: EdgeInsets.all(20), children: [
          SizedBox(height: 12),
          SkeletonText(width: 220, size: 18),
          SizedBox(height: 4),
          SkeletonText(lines: 3),
          SizedBox(height: 12),
          SkeletonBox(height: 48, radius: 24),
          SizedBox(height: 12),
          SkeletonRepeat(5, Padding(padding: EdgeInsets.only(bottom: 12), child: SkeletonBox.field())),
        ]),
        load: () async => await api.get('/host/payouts/bank-account') as Map,
        builder: (context, current, reload) => ListView(padding: const EdgeInsets.all(20), children: [
          if (current['label'] != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.account_balance_rounded, color: Brand.greenDeep),
                title: Text('${current['label']}'),
                subtitle: Text('Status: ${current['verification']}'
                    '${current['payouts_paused_until'] != null ? '\nPayouts paused until ${dateTime(DateTime.parse('${current['payouts_paused_until']}').toLocal())} after a change, for your security.' : ''}'),
              ),
            ),
          const SizedBox(height: 12),
          Text(current['label'] == null ? 'Add where your money goes' : 'Change payout account',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          const SizedBox(height: 4),
          const Text('Use an account in your own name; it must match your PAN. We check it before your first payout, '
              'and payouts pause for a day after any change so nobody else can redirect your money.',
              style: TextStyle(color: Brand.muted)),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'bank_account', label: Text('Bank account'), icon: Icon(Icons.account_balance_outlined)),
              ButtonSegment(value: 'vpa', label: Text('UPI'), icon: Icon(Icons.qr_code_rounded)),
            ],
            selected: {_method},
            onSelectionChanged: (s) => setState(() => _method = s.first),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _holder,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: 'Account holder name', errorText: _error?.field('account_holder')),
          ),
          const SizedBox(height: 12),
          if (_method == 'bank_account') ...[
            TextField(
              controller: _bankName,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: 'Bank name', errorText: _error?.field('bank_name')),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'savings', label: Text('Savings')),
                ButtonSegment(value: 'current', label: Text('Current')),
              ],
              selected: {_accountType},
              onSelectionChanged: (s) => setState(() => _accountType = s.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ifsc,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: 'IFSC', errorText: _error?.field('ifsc')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _account,
              keyboardType: TextInputType.number,
              obscureText: true,
              decoration: InputDecoration(labelText: 'Account number', errorText: _error?.field('account_number')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _account2,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Re-enter account number'),
            ),
            const SizedBox(height: 8),
            const Text('Also upload a photo of a cancelled cheque or your passbook front page under '
                '"Verify your identity and property", so we can match the account to you.',
                style: TextStyle(color: Brand.muted, fontSize: 13)),
          ] else
            TextField(
              controller: _vpa,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: 'UPI ID', hintText: 'name@bank', errorText: _error?.field('vpa')),
            ),
          if (_error != null && _error!.fieldErrors.isEmpty)
            Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!.message, style: const TextStyle(color: Brand.danger))),
          const SizedBox(height: 20),
          BusyButton(
            label: 'Save payout account',
            onPressed: () async {
              setState(() => _error = null);
              try {
                final saved = await api.post('/host/payouts/bank-account', {
                  'method': _method,
                  'account_holder': _holder.text.trim(),
                  if (_method == 'bank_account') ...{
                    'ifsc': _ifsc.text.trim().toUpperCase(),
                    'bank_name': _bankName.text.trim(),
                    'account_type': _accountType,
                    'account_number': _account.text.trim(),
                    'account_number_confirmation': _account2.text.trim(),
                  } else
                    'vpa': _vpa.text.trim(),
                });
                if (context.mounted) {
                  showSnack(context, saved is Map && saved['message'] != null ? '${saved['message']}' : 'Saved.');
                  Navigator.pop(context);
                }
              } on ApiException catch (e) {
                setState(() => _error = e);
              }
            },
          ),
          const SizedBox(height: 20),
          const SupportEmailCard(),
        ]),
      ),
    );
  }
}

/// Identity documents, reachable from the menu after approval too.
class VerificationScreen extends StatelessWidget {
  const VerificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.read<Session>().api;
    return Scaffold(
      appBar: AppBar(title: const Text('Verification documents')),
      body: AsyncView<Map>(
        skeleton: SkeletonList(children: List.filled(4, const _DocTileSkeleton())),
        load: () async => await api.get('/host/verification') as Map,
        builder: (context, d, reload) {
          final contactsMissing = ((d['contacts_missing'] as List?) ?? const []).cast<String>();
          return ListView(padding: const EdgeInsets.all(16), children: [
            VerifyContactsCard(missing: contactsMissing, onDone: reload),
            if (contactsMissing.isEmpty)
              for (final doc in (d['documents'] as List).cast<Map>())
                _DocTile(doc: doc.cast<String, dynamic>(), onChanged: reload),
            const SupportEmailCard(),
          ]);
        },
      ),
    );
  }
}

/// Shown while the host has no mobile number on their account.
class AddPhoneCard extends StatelessWidget {
  const AddPhoneCard({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    if ((session.account?.phone ?? '').isNotEmpty) return const SizedBox.shrink();
    return Card(
      color: Brand.vaultWash,
      child: ListTile(
        leading: const Icon(Icons.phone_iphone_rounded, color: Brand.vault),
        title: const Text('Add your mobile number'),
        subtitle: const Text('So guests and our team can reach you about bookings.'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfileScreen())),
      ),
    );
  }
}
