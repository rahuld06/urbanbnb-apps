import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/session.dart';
import '../../ui/format.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// Conversation list. [as] narrows to 'guest' or 'host' conversations.
class ThreadsScreen extends StatefulWidget {
  const ThreadsScreen({super.key, required this.as, this.showAppBar = true});
  final String as;
  final bool showAppBar;

  @override
  State<ThreadsScreen> createState() => _ThreadsScreenState();
}

class _ThreadsScreenState extends State<ThreadsScreen> {
  final _key = GlobalKey<AsyncViewState<List<ThreadSummary>>>();

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final body = !session.signedIn
        ? const EmptyState(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'Sign in to see messages',
            message: 'Messages with your host or guests appear here once you have a booking.')
        : AsyncView<List<ThreadSummary>>(
            key: _key,
            load: () async {
              final res = await session.api.get('/messages', query: {'as': widget.as}) as Map;
              return (res['data'] as List).map((e) => ThreadSummary((e as Map).cast<String, dynamic>())).toList();
            },
            builder: (context, threads, reload) => threads.isEmpty
                ? const EmptyState(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: 'No messages yet',
                    message: 'Each booking has its own conversation. Messages stay on UrbanBnB, which keeps you protected.')
                : RefreshIndicator(
                    onRefresh: reload,
                    child: ListView.separated(
                      itemCount: threads.length,
                      separatorBuilder: (_, __) => const Divider(height: 1, indent: 76),
                      itemBuilder: (context, i) {
                        final t = threads[i];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          leading: SizedBox(width: 48, height: 48, child: NetPhoto(t.listingPhoto, radius: 10)),
                          title: Row(children: [
                            Expanded(
                              child: Text(t.otherName,
                                  style: TextStyle(fontWeight: t.unread > 0 ? FontWeight.w800 : FontWeight.w600)),
                            ),
                            Text(relative(t.lastMessageAt), style: const TextStyle(fontSize: 12, color: Brand.muted)),
                          ]),
                          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            if (t.listingTitle != null)
                              Text(t.listingTitle!, maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12, color: Brand.muted)),
                            Text(t.lastMessage ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: t.unread > 0 ? Brand.ink : Brand.muted)),
                          ]),
                          trailing: t.unread > 0
                              ? CircleAvatar(radius: 11, backgroundColor: Brand.green,
                                  child: Text('${t.unread}', style: const TextStyle(fontSize: 11, color: Brand.onGreen)))
                              : null,
                          onTap: () async {
                            await Navigator.push(context, MaterialPageRoute(builder: (_) => ThreadScreen(threadId: t.id)));
                            reload();
                            session.refreshAccount(silent: true);
                          },
                        );
                      },
                    ),
                  ),
          );

    return widget.showAppBar ? Scaffold(appBar: AppBar(title: const Text('Messages')), body: body) : body;
  }
}

/// One conversation. Open by thread id, or by booking reference.
class ThreadScreen extends StatefulWidget {
  const ThreadScreen({super.key, this.threadId, this.bookingReference})
      : assert(threadId != null || bookingReference != null);
  final int? threadId;
  final String? bookingReference;

  @override
  State<ThreadScreen> createState() => _ThreadScreenState();
}

class _ThreadScreenState extends State<ThreadScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  ThreadSummary? _thread;
  Object? _error;
  bool _sending = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    // Light polling while the conversation is open; there are no push messages yet.
    _poll = Timer.periodic(const Duration(seconds: 15), (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _poll?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    final api = context.read<Session>().api;
    try {
      final path = widget.threadId != null
          ? '/messages/${widget.threadId}'
          : '/bookings/${widget.bookingReference}/thread';
      final res = (await api.get(path) as Map).cast<String, dynamic>();
      if (!mounted) return;
      final before = _thread?.messages.length ?? 0;
      setState(() {
        _thread = ThreadSummary(res);
        _error = null;
      });
      if ((_thread?.messages.length ?? 0) != before) _toBottom();
    } catch (e) {
      if (!quiet && mounted) setState(() => _error = e);
    }
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _thread == null || _sending) return;
    setState(() => _sending = true);
    try {
      final res = (await context.read<Session>().api.post('/messages/${_thread!.id}', {'body': text}) as Map);
      _text.clear();
      final warning = res['warning'];
      if (warning is String && warning.isNotEmpty && mounted) {
        showDialog(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Keep it on UrbanBnB'),
            content: Text(warning),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
          ),
        );
      }
      await _load(quiet: true);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _thread;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t?.otherName ?? 'Conversation'),
          if (t?.listingTitle != null)
            Text('${t!.listingTitle} · ${t.bookingDates ?? ''}',
                style: const TextStyle(fontSize: 12, color: Brand.muted, fontWeight: FontWeight.w500)),
        ]),
      ),
      body: _error != null && t == null
          ? ErrorRetry(message: errorText(_error!), onRetry: _load)
          : t == null
              ? const Center(child: CircularProgressIndicator())
              : Column(children: [
                  Expanded(
                    child: t.messages.isEmpty
                        ? const EmptyState(
                            icon: Icons.waving_hand_outlined,
                            title: 'Say hello',
                            message: 'Ask about arrival times, directions or anything about the stay. '
                                'Phone numbers and payments outside UrbanBnB are not allowed, for your protection.')
                        : ListView.builder(
                            controller: _scroll,
                            padding: const EdgeInsets.all(12),
                            itemCount: t.messages.length,
                            itemBuilder: (context, i) => _Bubble(t.messages[i]),
                          ),
                  ),
                  if (t.isClosed)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      color: Brand.shell,
                      child: const Text('This conversation is closed.', textAlign: TextAlign.center),
                    )
                  else
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 8, 8),
                        child: Row(children: [
                          Expanded(
                            child: TextField(
                              controller: _text,
                              minLines: 1,
                              maxLines: 5,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(hintText: 'Write a message'),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton.filled(
                            onPressed: _sending ? null : _send,
                            icon: _sending
                                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.send_rounded),
                          ),
                        ]),
                      ),
                    ),
                ]),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.m);
  final ChatMessage m;

  @override
  Widget build(BuildContext context) {
    if (m.isSystem) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: Brand.shell, borderRadius: BorderRadius.circular(999)),
            child: Text(m.body, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Brand.body)),
          ),
        ),
      );
    }
    final mine = m.mine;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        decoration: BoxDecoration(
          color: mine ? Brand.wash : Brand.shell,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4),
            bottomRight: Radius.circular(mine ? 4 : 16),
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Align(alignment: Alignment.centerLeft, child: Text(m.body, style: const TextStyle(color: Brand.ink))),
          const SizedBox(height: 4),
          Row(mainAxisSize: MainAxisSize.min, children: [
            if (m.flagged) const Icon(Icons.flag_outlined, size: 12, color: Brand.vault),
            Text(m.createdAt != null ? dateTime(m.createdAt!) : '', style: const TextStyle(fontSize: 10, color: Brand.muted)),
          ]),
        ]),
      ),
    );
  }
}
