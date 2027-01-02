import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../../api/api_client.dart';
import '../../config.dart';
import '../../models/models.dart';
import '../../state/session.dart';
import '../../ui/format.dart';
import '../../ui/live_location.dart';
import '../../ui/skeletons.dart';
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
            skeleton: SkeletonList(
              padding: EdgeInsets.zero,
              separator: const Divider(height: 1, indent: 76),
              children: List.filled(
                  9,
                  const SkeletonTile(
                      leading: 48,
                      leadingRadius: 10,
                      subtitles: 2,
                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 6))),
            ),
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
                            Text(relative(t.lastMessageAt), style: TextStyle(fontSize: 12, color: context.muted)),
                          ]),
                          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            if (t.listingTitle != null)
                              Text(t.listingTitle!, maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, color: context.muted)),
                            Text(t.lastMessage ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: t.unread > 0 ? Theme.of(context).colorScheme.onSurface : context.muted)),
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

  /// Your message while the server has not answered yet.
  ChatMessage? _outgoing;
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
    setState(() {
      _sending = true;
      _outgoing = ChatMessage({'body': text, 'mine': true});
    });
    _text.clear();
    _toBottom();
    try {
      final res = (await context.read<Session>().api.post('/messages/${_thread!.id}', {'body': text}) as Map);
      if (!mounted) return;
      final sent = ChatMessage((res['message'] as Map).cast<String, dynamic>());
      // The 15-second refresh may have brought it already.
      if (_thread!.messages.every((m) => m.id != sent.id)) {
        _thread = ThreadSummary({
          ..._thread!.raw,
          'messages': [...?(_thread!.raw['messages'] as List?), sent.raw],
        });
      }
      final warning = res['warning'];
      if (warning is String && warning.isNotEmpty) {
        showDialog(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Keep it on UrbanBnB'),
            content: Text(warning),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      // Back in the box, before anything typed since.
      _text.text = _text.text.isEmpty ? text : '$text\n${_text.text}';
      showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _outgoing = null;
        });
      }
    }
  }

  /// Live photo: straight from the camera (no gallery), with where and when it was taken.
  Future<void> _sendPhoto() async {
    if (_thread == null || _sending) return;
    final XFile? shot;
    try {
      shot = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 82, maxWidth: 1600);
    } catch (e) {
      if (mounted) showSnack(context, 'The camera could not open. Allow camera access for UrbanBnB in your phone settings.', error: true);
      return;
    }
    if (shot == null || !mounted) return;

    final pos = await livePhotoPosition(context);
    if (pos == null) return;
    await _upload({
      'latitude': '${pos.latitude}',
      'longitude': '${pos.longitude}',
      'accuracy': '${pos.accuracy.round()}',
      'captured_at': DateTime.now().toUtc().toIso8601String(),
    }, UploadFile('photo', shot.path));
  }

  /// Short video: recorded with the camera, at most 10 seconds (the server checks again).
  Future<void> _sendVideo() async {
    if (_thread == null || _sending) return;
    final XFile? clip;
    try {
      clip = await ImagePicker().pickVideo(source: ImageSource.camera, maxDuration: const Duration(seconds: 10));
    } catch (e) {
      if (mounted) showSnack(context, 'The camera could not open. Allow camera access for UrbanBnB in your phone settings.', error: true);
      return;
    }
    if (clip == null || !mounted) return;

    final file = File(clip.path);
    if (await file.length() > 20 * 1024 * 1024) {
      if (mounted) showSnack(context, 'Videos can be at most 20 MB. Record a shorter clip.', error: true);
      return;
    }
    final probe = VideoPlayerController.file(file);
    try {
      await probe.initialize();
      final seconds = probe.value.duration.inMilliseconds / 1000;
      if (seconds > 10.5) {
        if (mounted) showSnack(context, 'Videos can be at most 10 seconds. This one is ${seconds.toStringAsFixed(1)} seconds.', error: true);
        return;
      }
    } catch (_) {
      if (mounted) showSnack(context, 'Could not read this video. Record it again with the camera.', error: true);
      return;
    } finally {
      await probe.dispose();
    }
    await _upload({'captured_at': DateTime.now().toUtc().toIso8601String()}, UploadFile('video', clip.path));
  }

  Future<void> _upload(Map<String, String> fields, UploadFile file) async {
    setState(() => _sending = true);
    try {
      final text = _text.text.trim();
      await context.read<Session>().api.upload('/messages/${_thread!.id}',
          fields: {...fields, if (text.isNotEmpty) 'body': text}, files: [file]);
      _text.clear();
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
    final messages = [...?t?.messages, if (_outgoing != null) _outgoing!];
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t?.otherName ?? 'Conversation'),
          if (t?.listingTitle != null)
            Text('${t!.listingTitle} · ${t.bookingDates ?? ''}',
                style: TextStyle(fontSize: 12, color: context.muted, fontWeight: FontWeight.w500)),
        ]),
      ),
      body: _error != null && t == null
          ? ErrorRetry(message: errorText(_error!), onRetry: _load)
          : t == null
              ? const _ChatSkeleton()
              : Column(children: [
                  Expanded(
                    child: messages.isEmpty
                        ? const EmptyState(
                            icon: Icons.waving_hand_outlined,
                            title: 'Say hello',
                            message: 'Ask about arrival times, directions or anything about the stay. '
                                'Phone numbers and payments outside UrbanBnB are not allowed, for your protection.')
                        : ListView.builder(
                            controller: _scroll,
                            padding: const EdgeInsets.all(12),
                            itemCount: messages.length,
                            itemBuilder: (context, i) => _Bubble(messages[i]),
                          ),
                  ),
                  if (t.isClosed)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      color: context.shell,
                      child: const Text('This conversation is closed.', textAlign: TextAlign.center),
                    )
                  else
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 8, 8),
                        child: Row(children: [
                          IconButton(
                            tooltip: 'Live photo (with location)',
                            onPressed: _sending ? null : _sendPhoto,
                            icon: const Icon(Icons.photo_camera_outlined),
                          ),
                          IconButton(
                            tooltip: 'Video (up to 10 seconds)',
                            onPressed: _sending ? null : _sendVideo,
                            icon: const Icon(Icons.videocam_outlined),
                          ),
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

/// Bubbles on both sides and the message bar, while the conversation loads.
class _ChatSkeleton extends StatelessWidget {
  const _ChatSkeleton();

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: SkeletonList(padding: const EdgeInsets.all(12), children: [
            for (final (mine, width) in const [(false, 220.0), (true, 180.0), (false, 250.0), (false, 150.0), (true, 230.0)])
              Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: SkeletonBox(width: width, height: 56, radius: 16),
                ),
              ),
          ]),
        ),
        const SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 6, 8, 8),
            child: Skeleton(
              child: Row(children: [
                Padding(padding: EdgeInsets.all(4), child: SkeletonBox(width: 40, height: 40, radius: 20)),
                Padding(padding: EdgeInsets.all(4), child: SkeletonBox(width: 40, height: 40, radius: 20)),
                Expanded(child: SkeletonBox.field()),
                SizedBox(width: 6),
                Padding(padding: EdgeInsets.all(4), child: SkeletonBox(width: 40, height: 40, radius: 20)),
              ]),
            ),
          ),
        ),
      ]);
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.m);
  final ChatMessage m;

  /// The arrival guide sent on confirmation: a card, with our own links tappable.
  Widget _guide(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Brand.shell, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final line in m.body.split('\n'))
            if (line.startsWith('${AppConfig.webBase}/') || line.startsWith('https://www.google.com/maps/'))
              InkWell(
                onTap: () => openUrl(context, line, external: true),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(line,
                      style: const TextStyle(color: Brand.greenDeep, decoration: TextDecoration.underline)),
                ),
              )
            else
              SelectableText(line, style: const TextStyle(color: Brand.body)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    if (m.isSystem && m.body.contains('\n')) return _guide(context);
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
          if (m.attachmentUrl != null) _Media(m),
          if (m.body.trim().isNotEmpty)
            Align(alignment: Alignment.centerLeft, child: Text(m.body, style: const TextStyle(color: Brand.ink))),
          const SizedBox(height: 4),
          Row(mainAxisSize: MainAxisSize.min, children: [
            if (m.flagged) const Icon(Icons.flag_outlined, size: 12, color: Brand.vault),
            Text(m.createdAt != null ? dateTime(m.createdAt!) : 'Sending…', style: const TextStyle(fontSize: 10, color: Brand.muted)),
          ]),
        ]),
      ),
    );
  }
}

/// A photo (tap to enlarge, location under it) or a video (tap to play).
class _Media extends StatelessWidget {
  const _Media(this.m);
  final ChatMessage m;

  @override
  Widget build(BuildContext context) {
    final url = m.attachmentUrl!;
    final isVideo = m.attachmentKind == 'video';
    final where = m.latitude != null && m.longitude != null
        ? '📍 ${m.latitude!.toStringAsFixed(5)}, ${m.longitude!.toStringAsFixed(5)}'
            '${m.accuracyM != null ? ' (±${m.accuracyM} m)' : ''}'
        : null;
    final when = m.capturedAt != null ? dateTime(m.capturedAt!) : null;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      GestureDetector(
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => isVideo ? _VideoScreen(url: url) : _PhotoScreen(url: url))),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: isVideo
              ? Container(
                  width: 220,
                  height: 140,
                  color: Colors.black,
                  alignment: Alignment.center,
                  child: const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 52),
                )
              : Image.network(url,
                  width: 220,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(
                      width: 220, height: 120, child: Center(child: Icon(Icons.broken_image_outlined)))),
        ),
      ),
      if (where != null || when != null)
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 2),
          child: InkWell(
            onTap: where == null
                ? null
                : () => launchUrl(Uri.parse('https://www.google.com/maps?q=${m.latitude},${m.longitude}'),
                    mode: LaunchMode.externalApplication),
            child: Text([where, when].whereType<String>().join(' · '),
                style: const TextStyle(fontSize: 11, color: Brand.body, decoration: TextDecoration.underline)),
          ),
        ),
    ]);
  }
}

class _PhotoScreen extends StatelessWidget {
  const _PhotoScreen({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: Center(child: InteractiveViewer(child: Image.network(url))),
      );
}

class _VideoScreen extends StatefulWidget {
  const _VideoScreen({required this.url});
  final String url;

  @override
  State<_VideoScreen> createState() => _VideoScreenState();
}

class _VideoScreenState extends State<_VideoScreen> {
  late final VideoPlayerController _c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
  Object? _error;

  @override
  void initState() {
    super.initState();
    _c.initialize().then((_) {
      if (mounted) setState(() {});
      _c.play();
    }).catchError((Object e) {
      if (mounted) setState(() => _error = e);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: Center(
          child: _error != null
              ? const Text('This video could not be played.', style: TextStyle(color: Colors.white))
              : !_c.value.isInitialized
                  ? const CircularProgressIndicator()
                  : GestureDetector(
                      onTap: () => setState(() => _c.value.isPlaying ? _c.pause() : _c.play()),
                      child: AspectRatio(aspectRatio: _c.value.aspectRatio, child: VideoPlayer(_c)),
                    ),
        ),
      );
}
