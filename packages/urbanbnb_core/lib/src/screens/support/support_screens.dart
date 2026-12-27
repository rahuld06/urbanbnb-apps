import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../state/session.dart';
import '../../ui/format.dart';
import '../../ui/support_email.dart';
import '../../ui/skeletons.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// Help centre: contact options, help pages and the person's tickets.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final meta = session.meta;
    final support = meta?.support ?? const {};
    final phone = support['phone']?.toString();
    final whatsapp = support['whatsapp']?.toString();

    return Scaffold(
      appBar: AppBar(title: const Text('Help')),
      body: ListView(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Talk to us',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                    if (support['hours'] != null) ...[
                      const SizedBox(height: 4),
                      Text('${support['hours']}',
                          style: const TextStyle(color: Brand.muted)),
                    ],
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      if (phone != null)
                        OutlinedButton.icon(
                          onPressed: () => openUrl(
                              context, 'tel:${phone.replaceAll(' ', '')}',
                              external: true),
                          icon: const Icon(Icons.call_outlined),
                          label: const Text('Call'),
                        ),
                      if (whatsapp != null)
                        OutlinedButton.icon(
                          onPressed: () => openUrl(
                              context, 'https://wa.me/$whatsapp',
                              external: true),
                          icon: const Icon(Icons.chat_outlined),
                          label: const Text('WhatsApp'),
                        ),
                    ]),
                  ]),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: SupportEmailCard(),
        ),
        if (session.signedIn)
          ListTile(
            leading: const Icon(Icons.support_agent_rounded),
            title: const Text('My support tickets'),
            subtitle: const Text('Report a problem and follow the reply'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const TicketsScreen())),
          ),
        const SectionTitle('Guides and policies'),
        for (final p in meta?.pages ?? const <Map<String, dynamic>>[])
          ListTile(
            title: Text('${p['title']}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => ContentPageScreen(
                        slug: '${p['slug']}', title: '${p['title']}'))),
          ),
        const SizedBox(height: 24),
      ]),
    );
  }
}

class ContentPageScreen extends StatelessWidget {
  const ContentPageScreen({super.key, required this.slug, required this.title});
  final String slug;
  final String title;

  @override
  Widget build(BuildContext context) {
    final api = context.read<Session>().api;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: AsyncView<Map>(
        skeleton: const SkeletonList(
          padding: EdgeInsets.all(20),
          separator: SizedBox(height: 18),
          children: [
            SkeletonText(width: 200, size: 22),
            SkeletonText(lines: 4),
            SkeletonText(lines: 6),
            SkeletonText(width: 160, size: 18),
            SkeletonText(lines: 5),
          ],
        ),
        load: () async => await api.get('/pages/$slug') as Map,
        builder: (context, page, _) =>
            ListView(padding: const EdgeInsets.all(20), children: [
          HtmlWidget(
            '${page['body_html'] ?? ''}',
            textStyle: const TextStyle(fontSize: 15, height: 1.55),
            onTapUrl: (url) {
              openUrl(context, url);
              return true;
            },
          ),
        ]),
      ),
    );
  }
}

class TicketsScreen extends StatefulWidget {
  const TicketsScreen({super.key});

  @override
  State<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends State<TicketsScreen> {
  final key = GlobalKey<AsyncViewState<List<Ticket>>>();

  @override
  Widget build(BuildContext context) {
    final api = context.read<Session>().api;
    return Scaffold(
      appBar: AppBar(title: const Text('Support tickets')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final ok = await Navigator.push<bool>(context,
              MaterialPageRoute(builder: (_) => const NewTicketScreen()));
          if (ok == true) key.currentState?.reload();
        },
        icon: const Icon(Icons.add),
        label: const Text('New ticket'),
      ),
      body: AsyncView<List<Ticket>>(
        skeleton: SkeletonList(
          padding: EdgeInsets.zero,
          separator: const Divider(height: 1),
          children: List.filled(8, const SkeletonTile(trailing: SkeletonChip())),
        ),
        key: key,
        load: () async => ((await api.get('/tickets') as Map)['data'] as List)
            .map((e) => Ticket((e as Map).cast<String, dynamic>()))
            .toList(),
        builder: (context, tickets, reload) => tickets.isEmpty
            ? const EmptyState(
                icon: Icons.support_agent_rounded,
                title: 'No tickets',
                message:
                    'If something goes wrong, open a ticket and we will reply here.')
            : RefreshIndicator(
                onRefresh: reload,
                child: ListView.separated(
                  itemCount: tickets.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final t = tickets[i];
                    return ListTile(
                      title: Text(t.subject,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${t.reference} · ${t.categoryLabel}'),
                      trailing: StatusChip(t.statusLabel,
                          tone: t.status == 'resolved' || t.status == 'closed'
                              ? ChipTone.good
                              : (t.status == 'waiting_customer'
                                  ? ChipTone.warn
                                  : ChipTone.neutral)),
                      onTap: () async {
                        await Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => TicketScreen(id: t.id)));
                        reload();
                      },
                    );
                  },
                ),
              ),
      ),
    );
  }
}

class NewTicketScreen extends StatefulWidget {
  const NewTicketScreen({super.key, this.bookingReference});
  final String? bookingReference;

  @override
  State<NewTicketScreen> createState() => _NewTicketScreenState();
}

class _NewTicketScreenState extends State<NewTicketScreen> {
  String? _category;
  final _subject = TextEditingController();
  final _body = TextEditingController();
  final List<XFile> _files = [];
  ApiException? _error;

  @override
  Widget build(BuildContext context) {
    final cats =
        context.read<Session>().meta?.ticketCategories ?? const <Option>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Report a problem')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (widget.bookingReference != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text('About booking ${widget.bookingReference}',
                style: const TextStyle(color: Brand.muted)),
          ),
        DropdownButtonFormField<String>(
          initialValue: _category,
          isExpanded: true,
          decoration: InputDecoration(
              labelText: 'What is it about?',
              errorText: _error?.field('category')),
          items: [
            for (final c in cats)
              DropdownMenuItem(value: c.value, child: Text(c.label))
          ],
          onChanged: (v) => setState(() => _category = v),
        ),
        const SizedBox(height: 12),
        TextField(
            controller: _subject,
            decoration: InputDecoration(
                labelText: 'Subject', errorText: _error?.field('subject'))),
        const SizedBox(height: 12),
        TextField(
          controller: _body,
          minLines: 5,
          maxLines: 10,
          decoration: InputDecoration(
            labelText: 'What happened?',
            alignLabelWithHint: true,
            errorText: _error?.field('body'),
            errorMaxLines: 2,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final f in _files)
            Chip(
                label: Text(f.name, overflow: TextOverflow.ellipsis),
                onDeleted: () => setState(() => _files.remove(f))),
          if (_files.length < 5)
            ActionChip(
              avatar: const Icon(Icons.attach_file, size: 18),
              label: const Text('Add photo'),
              onPressed: () async {
                final picked = await ImagePicker()
                    .pickMultiImage(imageQuality: 80, maxWidth: 2000);
                setState(() => _files.addAll(picked.take(5 - _files.length)));
              },
            ),
        ]),
        if (_error != null && _error!.fieldErrors.isEmpty)
          Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!.message,
                  style: const TextStyle(color: Brand.danger))),
        const SizedBox(height: 24),
        BusyButton(
          label: 'Send',
          onPressed: () async {
            setState(() => _error = null);
            try {
              await context.read<Session>().api.upload('/tickets', fields: {
                'category': _category ?? '',
                'subject': _subject.text.trim(),
                'body': _body.text.trim(),
                if (widget.bookingReference != null)
                  'booking_reference': widget.bookingReference!,
              }, files: [
                for (final f in _files)
                  UploadFile('files[]', f.path, filename: f.name),
              ]);
              if (context.mounted) {
                showSnack(context,
                    'Ticket sent. We usually reply within a few hours.');
                Navigator.pop(context, true);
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

class TicketScreen extends StatefulWidget {
  const TicketScreen({super.key, required this.id});
  final int id;

  @override
  State<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends State<TicketScreen> {
  final _reply = TextEditingController();
  final _key = GlobalKey<AsyncViewState<Ticket>>();

  @override
  Widget build(BuildContext context) {
    final api = context.read<Session>().api;
    return Scaffold(
      appBar: AppBar(title: const Text('Ticket')),
      body: AsyncView<Ticket>(
        skeleton: const SkeletonList(children: [
          SkeletonText(width: 240, size: 22, lineHeight: 1.27),
          SizedBox(height: 6),
          Row(children: [
            SkeletonText(width: 90),
            SizedBox(width: 8),
            SkeletonChip(),
          ]),
          SizedBox(height: 16),
          SkeletonRepeat(3, Card(
              margin: EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonText(width: 170, size: 13),
                      SizedBox(height: 6),
                      SkeletonText(lines: 2),
                    ]),
              ),
            )),
        ]),
        key: _key,
        load: () async => Ticket((await api.get('/tickets/${widget.id}') as Map)
            .cast<String, dynamic>()),
        builder: (context, t, reload) => Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Text(t.subject,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Row(children: [
                Text('${t.reference} · ',
                    style: const TextStyle(color: Brand.muted)),
                StatusChip(t.statusLabel),
              ]),
              const SizedBox(height: 16),
              for (final m in t.messages)
                Card(
                  color: m.isStaff ? Brand.wash : null,
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              '${m.sender} · ${m.createdAt != null ? dateTime(m.createdAt!) : ''}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 13)),
                          const SizedBox(height: 6),
                          Text(m.body),
                          for (final a in m.attachments)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Row(children: [
                                const Icon(Icons.attachment,
                                    size: 16, color: Brand.muted),
                                const SizedBox(width: 4),
                                Expanded(
                                    child: Text('${a['name']}',
                                        style: const TextStyle(
                                            color: Brand.muted))),
                              ]),
                            ),
                        ]),
                  ),
                ),
            ]),
          ),
          if (t.status != 'closed')
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 8, 8),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _reply,
                      minLines: 1,
                      maxLines: 5,
                      decoration: const InputDecoration(hintText: 'Reply'),
                    ),
                  ),
                  IconButton.filled(
                    icon: const Icon(Icons.send_rounded),
                    onPressed: () async {
                      if (_reply.text.trim().length < 2) return;
                      try {
                        await api.post('/tickets/${t.id}/reply',
                            {'body': _reply.text.trim()});
                        _reply.clear();
                        reload();
                      } catch (e) {
                        if (context.mounted)
                          showSnack(context, errorText(e), error: true);
                      }
                    },
                  ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}
