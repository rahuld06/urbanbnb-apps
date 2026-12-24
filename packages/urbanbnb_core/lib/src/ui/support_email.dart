import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/session.dart';
import 'theme.dart';
import 'widgets.dart';

/// The support inbox for whichever app this is, with "write" and "copy".
/// The address comes from the server (GET /app-config), so it can change without an update.
class SupportEmailCard extends StatelessWidget {
  const SupportEmailCard({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final email = session.supportEmail;
    final subject = session.hostApp ? 'Host Support Request' : 'Guest Support Request';
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Email support', style: TextStyle(color: Brand.muted, fontSize: 13)),
          const SizedBox(height: 2),
          Text(email, style: const TextStyle(fontWeight: FontWeight.w700)),
          Wrap(spacing: 4, children: [
            TextButton.icon(
              onPressed: () =>
                  openUrl(context, 'mailto:$email?subject=${Uri.encodeComponent(subject)}', external: true),
              icon: const Icon(Icons.mail_outline),
              label: const Text('Write to us'),
            ),
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: email));
                if (context.mounted) showSnack(context, 'Email address copied.');
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copy Email'),
            ),
          ]),
        ]),
      ),
    );
  }
}
