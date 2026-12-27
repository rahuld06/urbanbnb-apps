import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../state/session.dart';
import '../../state/social_auth.dart';
import '../../ui/format.dart';
import '../../ui/skeletons.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../messages/message_screens.dart';

/// Personal details, photo, emergency contact. Mirrors /account on the website.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final Account a = context.read<Session>().account!;
  late final _name = TextEditingController(text: a.name);
  late final _email = TextEditingController(text: a.needsEmail ? '' : a.email);
  late final _phone = TextEditingController(text: a.phone ?? '');
  late final _dob = TextEditingController(text: a.dateOfBirth ?? '');
  late final _ecName = TextEditingController(text: a.emergencyName ?? '');
  late final _ecPhone = TextEditingController(text: a.emergencyPhone ?? '');
  ApiException? _error;

  Future<void> _save() async {
    final session = context.read<Session>();
    setState(() => _error = null);
    try {
      await session.api.patch('/account', {
        'name': _name.text.trim(),
        if (_email.text.trim().isNotEmpty) 'email': _email.text.trim(),
        'phone': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        'date_of_birth': _dob.text.trim().isEmpty ? null : _dob.text.trim(),
        'emergency_contact_name':
            _ecName.text.trim().isEmpty ? null : _ecName.text.trim(),
        'emergency_contact_phone':
            _ecPhone.text.trim().isEmpty ? null : _ecPhone.text.trim(),
      });
      await session.refreshAccount();
      if (mounted) {
        showSnack(context, 'Your details are saved.');
        Navigator.pop(context);
      }
    } on ApiException catch (e) {
      setState(() => _error = e);
    }
  }

  Future<void> _pickPhoto() async {
    final session = context.read<Session>();
    final file = await ImagePicker().pickImage(
        source: ImageSource.gallery, maxWidth: 1200, imageQuality: 85);
    if (file == null) return;
    try {
      await session.api
          .upload('/account/avatar', files: [UploadFile('avatar', file.path)]);
      await session.refreshAccount();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<Session>().account ?? a;
    return Scaffold(
      appBar: AppBar(title: const Text('Personal details')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Center(
          child: Stack(children: [
            Avatar(
                url: account.avatarUrl, initials: account.initials, size: 88),
            Positioned(
              right: 0,
              bottom: 0,
              child: IconButton.filled(
                  onPressed: _pickPhoto,
                  icon: const Icon(Icons.photo_camera_outlined, size: 18)),
            ),
          ]),
        ),
        const SizedBox(height: 20),
        TextField(
            controller: _name,
            decoration: InputDecoration(
                labelText: 'Full name', errorText: _error?.field('name'))),
        const SizedBox(height: 12),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: 'Email',
            helperText: a.needsEmail
                ? 'Add an email so we can send booking confirmations.'
                : null,
            errorText: _error?.field('email'),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
              labelText: 'Mobile number', errorText: _error?.field('phone')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _dob,
          readOnly: true,
          decoration: InputDecoration(
              labelText: 'Date of birth',
              errorText: _error?.field('date_of_birth')),
          onTap: () async {
            final now = DateTime.now();
            final d = await showDatePicker(
              context: context,
              initialDate:
                  DateTime.tryParse(_dob.text) ?? DateTime(now.year - 25),
              firstDate: DateTime(1920),
              lastDate: DateTime(now.year - 18, now.month, now.day),
            );
            if (d != null) _dob.text = ymd(d);
          },
        ),
        const SectionTitle('Emergency contact',
            padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
        TextField(
            controller: _ecName,
            decoration: const InputDecoration(labelText: 'Name')),
        const SizedBox(height: 12),
        TextField(
          controller: _ecPhone,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
              labelText: 'Phone',
              errorText: _error?.field('emergency_contact_phone')),
        ),
        if (_error != null && _error!.fieldErrors.isEmpty) ...[
          const SizedBox(height: 12),
          Text(_error!.message, style: const TextStyle(color: Brand.danger)),
        ],
        const SizedBox(height: 24),
        BusyButton(label: 'Save', onPressed: _save),
      ]),
    );
  }
}

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  ApiException? _error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Change password')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        TextField(
          controller: _current,
          obscureText: true,
          decoration: InputDecoration(
              labelText: 'Current password',
              errorText: _error?.field('current_password')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _new,
          obscureText: true,
          decoration: InputDecoration(
            labelText: 'New password',
            helperText:
                'At least 10 characters, upper and lower case, and a number.',
            errorText: _error?.field('password'),
            errorMaxLines: 3,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
            controller: _confirm,
            obscureText: true,
            decoration:
                const InputDecoration(labelText: 'Confirm new password')),
        const SizedBox(height: 24),
        BusyButton(
          label: 'Change password',
          onPressed: () async {
            setState(() => _error = null);
            try {
              await context.read<Session>().api.post('/account/password', {
                'current_password': _current.text,
                'password': _new.text,
                'password_confirmation': _confirm.text,
              });
              if (context.mounted) {
                showSnack(context,
                    'Password changed. Other devices have been signed out.');
                Navigator.pop(context);
              }
            } on ApiException catch (e) {
              setState(() => _error = e);
            }
          },
        ),
        if (_error != null && _error!.fieldErrors.isEmpty)
          Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!.message,
                  style: const TextStyle(color: Brand.danger))),
      ]),
    );
  }
}

class SetPasswordScreen extends StatefulWidget {
  const SetPasswordScreen({super.key});

  @override
  State<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends State<SetPasswordScreen> {
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  ApiException? _error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Set a password')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        const Text(
          'You signed in with Google or phone. Set a password so you can also sign in with your email.',
          style: TextStyle(color: Brand.muted),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _new,
          obscureText: true,
          decoration: InputDecoration(
            labelText: 'New password',
            helperText:
                'At least 10 characters, upper and lower case, and a number.',
            errorText: _error?.field('password'),
            errorMaxLines: 3,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _confirm,
          obscureText: true,
          decoration: InputDecoration(
            labelText: 'Confirm password',
            errorText: _error?.field('password_confirmation'),
          ),
        ),
        if (_error != null && _error!.fieldErrors.isEmpty) ...[
          const SizedBox(height: 12),
          Text(_error!.message, style: const TextStyle(color: Brand.danger)),
        ],
        const SizedBox(height: 24),
        BusyButton(
          label: 'Set password',
          onPressed: () async {
            setState(() => _error = null);
            try {
              await context.read<Session>().api.post('/account/set-password', {
                'password': _new.text,
                'password_confirmation': _confirm.text,
              });
              await context.read<Session>().refreshAccount();
              if (context.mounted) {
                showSnack(context,
                    'Password set. You can now sign in with email and password.');
                Navigator.pop(context);
              }
            } on ApiException catch (e) {
              setState(() => _error = e);
            }
          },
        ),
      ]),
    );
  }
}

class EmailPreferencesScreen extends StatefulWidget {
  const EmailPreferencesScreen({super.key});

  @override
  State<EmailPreferencesScreen> createState() => _EmailPreferencesScreenState();
}

class _EmailPreferencesScreenState extends State<EmailPreferencesScreen> {
  late final Map<String, bool> _chosen =
      Map.of(context.read<Session>().account!.notificationEmails);

  @override
  Widget build(BuildContext context) {
    final options =
        context.read<Session>().meta?.notificationEmails ?? const <Option>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Email preferences')),
      body: ListView(children: [
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
              'Booking confirmations, payments and security emails always arrive. Choose the rest:',
              style: TextStyle(color: Brand.muted)),
        ),
        for (final o in options)
          SwitchListTile(
            title: Text(o.label),
            value: _chosen[o.value] ?? true,
            onChanged: (v) => setState(() => _chosen[o.value] = v),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: BusyButton(
            label: 'Save',
            onPressed: () async {
              final session = context.read<Session>();
              try {
                await session.api.post('/account/notifications', {
                  'emails': _chosen.entries
                      .where((e) => e.value)
                      .map((e) => e.key)
                      .toList()
                });
                await session.refreshAccount();
                if (context.mounted) {
                  showSnack(context, 'Email preferences saved.');
                  Navigator.pop(context);
                }
              } catch (e) {
                if (context.mounted)
                  showSnack(context, errorText(e), error: true);
              }
            },
          ),
        ),
      ]),
    );
  }
}

class DeactivateAccountScreen extends StatefulWidget {
  const DeactivateAccountScreen({super.key});

  @override
  State<DeactivateAccountScreen> createState() =>
      _DeactivateAccountScreenState();
}

class _DeactivateAccountScreenState extends State<DeactivateAccountScreen> {
  final _confirm = TextEditingController();
  final _password = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Close your account')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        const Text(
          'Closing your account signs you out everywhere and takes any live listings offline. '
          'Stays that have not finished must be completed or cancelled first. '
          'Email us within 30 days if you change your mind.',
        ),
        const SizedBox(height: 20),
        TextField(
            controller: _confirm,
            decoration:
                const InputDecoration(labelText: 'Type DEACTIVATE to confirm')),
        const SizedBox(height: 12),
        TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Your password')),
        const SizedBox(height: 24),
        BusyButton(
          label: 'Close my account',
          onPressed: () async {
            final session = context.read<Session>();
            try {
              await session.api.post('/account/deactivate', {
                'confirm': _confirm.text.trim(),
                'password': _password.text
              });
              await SocialAuth.signOut();
              await session.logout();
              if (context.mounted)
                Navigator.of(context).popUntil((r) => r.isFirst);
            } catch (e) {
              if (context.mounted)
                showSnack(context, errorText(e), error: true);
            }
          },
        ),
      ]),
    );
  }
}

/// The in-app notification feed (booking requests, payouts, approvals…).
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, this.onOpenBooking});
  final void Function(BuildContext context, String reference)? onOpenBooking;

  @override
  Widget build(BuildContext context) {
    final api = context.read<Session>().api;
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: AsyncView<List<AppNotification>>(
        skeleton: SkeletonList(
          padding: EdgeInsets.zero,
          separator: const Divider(height: 1),
          children: List.filled(10, const SkeletonTile(leading: 24)),
        ),
        load: () async {
          final page = PageResult.parse(
              await api.get('/notifications'), AppNotification.new);
          try {
            await api.post('/notifications/read');
          } catch (_) {}
          return page.items;
        },
        builder: (context, items, reload) => items.isEmpty
            ? const EmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'Nothing new',
                message: 'Booking updates and payouts show up here.')
            : RefreshIndicator(
                onRefresh: reload,
                child: ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final n = items[i];
                    return ListTile(
                      leading: Icon(
                          n.read
                              ? Icons.notifications_none_rounded
                              : Icons.notifications_active_rounded,
                          color: n.read ? Brand.muted : Brand.greenDeep),
                      title: Text(n.title,
                          style: TextStyle(
                              fontWeight:
                                  n.read ? FontWeight.w500 : FontWeight.w700)),
                      subtitle: Text(relative(n.createdAt)),
                      onTap: n.threadId != null
                          ? () => Navigator.push(context,
                              MaterialPageRoute(builder: (_) => ThreadScreen(threadId: n.threadId)))
                          : n.bookingReference != null && onOpenBooking != null
                              ? () => onOpenBooking!(context, n.bookingReference!)
                              : null,
                    );
                  },
                ),
              ),
      ),
    );
  }
}

/// Reminder banner when the email address is unconfirmed.
class VerifyEmailBanner extends StatelessWidget {
  const VerifyEmailBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final a = context.watch<Session>().account;
    if (a == null || a.emailVerified || a.needsEmail)
      return const SizedBox.shrink();
    return Container(
      color: Brand.vaultWash,
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(children: [
        const Icon(Icons.mark_email_unread_outlined, color: Brand.vault),
        const SizedBox(width: 10),
        Expanded(
            child: Text('Confirm ${a.email} so booking emails reach you.',
                style: const TextStyle(color: Brand.vault))),
        TextButton(
          onPressed: () async {
            try {
              await context.read<Session>().api.post('/account/verify-email');
              if (context.mounted)
                showSnack(
                    context, 'Sent. Check your inbox, and the spam folder.');
            } catch (e) {
              if (context.mounted)
                showSnack(context, errorText(e), error: true);
            }
          },
          child: const Text('Send link'),
        ),
      ]),
    );
  }
}
