import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

/// "First, verify your mobile number and Gmail": both must be proven (SMS code
/// and Google) before KYC. The Firebase ID token goes to POST /auth/link, which
/// adds the verified contact to this account without signing anyone in.
class VerifyContactsCard extends StatelessWidget {
  const VerifyContactsCard({super.key, required this.missing, required this.onDone});

  /// From the server's `contacts_missing`, e.g. ["verified mobile number", "verified email"].
  final List<String> missing;
  final Future<void> Function() onDone;

  Future<void> _link(BuildContext context, String idToken) async {
    final session = context.read<Session>();
    await session.api.post('/auth/link', {'id_token': idToken});
    await session.refreshAccount(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    if (missing.isEmpty) return const SizedBox.shrink();
    final needPhone = missing.any((m) => m.contains('mobile'));
    final needEmail = missing.any((m) => m.contains('email'));
    return Card(
      color: context.vaultWash,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('First, verify your ${missing.join(' and ').replaceAll('verified ', '')}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 6),
          const Text('We need a mobile number and a Gmail address that are really yours before we can check your '
              'documents. It takes a minute.'),
          if (!SocialAuth.available)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Verification is not set up in this version of the app. Please do it at urbanbnb.in/host.',
                  style: TextStyle(color: Brand.danger)),
            )
          else ...[
            if (needPhone)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.sms_outlined),
                  label: const Text('Verify your mobile number by SMS'),
                  onPressed: () async {
                    final ok = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PhoneLoginScreen(
                          title: 'Verify your mobile number',
                          initialNumber: context.read<Session>().account?.phone,
                          onIdToken: (t) => _link(context, t),
                        ),
                      ),
                    );
                    if (ok == true) {
                      if (context.mounted) showSnack(context, 'Mobile number verified.');
                      await onDone();
                    }
                  },
                ),
              ),
            if (needEmail)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.mail_outline),
                  label: const Text('Verify your Gmail with Google'),
                  onPressed: () async {
                    try {
                      final token = await SocialAuth.google();
                      if (token == null || !context.mounted) return;
                      await _link(context, token);
                      if (context.mounted) showSnack(context, 'Gmail verified.');
                      await onDone();
                    } catch (e) {
                      if (context.mounted) showSnack(context, errorText(e), error: true);
                    }
                  },
                ),
              ),
          ],
        ]),
      ),
    );
  }
}
