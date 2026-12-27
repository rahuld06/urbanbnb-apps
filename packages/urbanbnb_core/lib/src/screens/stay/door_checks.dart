import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../api/api_client.dart';
import '../../state/session.dart';
import '../../ui/skeletons.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// Check-in: the host shows a QR ("URBANBNB-IN|ref|code"), the guest scans it.
/// Check-out: the guest shows a QR ("URBANBNB-OUT|ref|code"), the host scans it.

/// Camera scanner for one kind of QR. Returns the 10-character code, or null.
class DoorScanScreen extends StatefulWidget {
  const DoorScanScreen({super.key, required this.prefix, required this.reference, required this.hint});
  final String prefix; // URBANBNB-IN or URBANBNB-OUT
  final String reference;
  final String hint;

  /// The code from a scanned QR or a typed code; null when it is not for [reference].
  static String? codeFrom(String raw, String prefix, String reference) {
    final parts = raw.trim().split('|').map((p) => p.trim()).toList();
    if (parts.length == 3) {
      if (parts[0].toUpperCase() != prefix || parts[1].toUpperCase() != reference.toUpperCase()) return null;
      return parts[2].toUpperCase();
    }
    final code = raw.trim().toUpperCase();
    return code.length == 10 ? code : null;
  }

  @override
  State<DoorScanScreen> createState() => _DoorScanScreenState();
}

class _DoorScanScreenState extends State<DoorScanScreen> {
  final _controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  bool _done = false;
  bool _warned = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _type() async {
    final typed = await promptText(context, 'Type the code', hint: 'The 10 characters under the QR', action: 'Use code', maxLines: 1);
    if (typed == null || !mounted) return;
    final code = DoorScanScreen.codeFrom(typed, widget.prefix, widget.reference);
    if (code == null) {
      showSnack(context, 'That code is not 10 characters.', error: true);
      return;
    }
    Navigator.pop(context, code);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan QR'), actions: [
        TextButton(onPressed: _type, child: const Text('Type code')),
      ]),
      body: Stack(children: [
        MobileScanner(
          controller: _controller,
          errorBuilder: (context, error, child) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                error.errorCode == MobileScannerErrorCode.permissionDenied
                    ? 'Camera access is off. Allow the camera for UrbanBnB in your phone settings, or tap "Type code".'
                    : 'The camera could not start. Tap "Type code" instead.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
          onDetect: (capture) {
            if (_done) return;
            for (final b in capture.barcodes) {
              final code = DoorScanScreen.codeFrom(b.rawValue ?? '', widget.prefix, widget.reference);
              if (code != null) {
                _done = true;
                Navigator.pop(context, code);
                return;
              }
            }
            if (!_warned && capture.barcodes.isNotEmpty) {
              _warned = true;
              showSnack(context, 'That QR is not for this booking. ${widget.hint}', error: true);
            }
          },
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(widget.hint,
                textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ),
      ]),
    );
  }
}

/// Shows a QR the other side scans. [load] returns {"code": ..., "qr": ...}.
class ShowQrScreen extends StatelessWidget {
  const ShowQrScreen({super.key, required this.title, required this.explain, required this.load});
  final String title;
  final String explain;
  final Future<Map<String, dynamic>> Function() load;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: AsyncView<Map<String, dynamic>>(
          skeleton: const SkeletonList(padding: EdgeInsets.all(24), children: [
            SkeletonText(lines: 2),
            SizedBox(height: 24),
            Center(child: SkeletonBox(width: 272, height: 272)),
            SizedBox(height: 16),
            Center(child: SkeletonText(width: 180, size: 30)),
          ]),
          load: load,
          builder: (context, d, reload) => ListView(padding: const EdgeInsets.all(24), children: [
            Text(explain, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            Center(
              child: Container(
                padding: const EdgeInsets.all(16),
                color: Colors.white,
                child: QrImageView(data: '${d['qr']}', size: 240),
              ),
            ),
            const SizedBox(height: 16),
            SelectableText('${d['code']}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: 4)),
          ]),
        ),
      );
}

/// The room checklist (check-in by the guest, check-out by the host), with notes
/// and, for check-out, up to [maxPhotos] photos. Returns true when sent.
class DoorChecklistScreen extends StatefulWidget {
  const DoorChecklistScreen({
    super.key,
    required this.title,
    required this.kind, // check_in | check_out
    required this.code,
    required this.submit,
    this.maxPhotos = 0,
  });
  final String title;
  final String kind;
  final String code;
  final int maxPhotos;
  final Future<void> Function(Map<String, bool> answers, String notes, List<XFile> photos) submit;

  @override
  State<DoorChecklistScreen> createState() => _DoorChecklistScreenState();
}

class _DoorChecklistScreenState extends State<DoorChecklistScreen> {
  final _notes = TextEditingController();
  final Map<String, bool> _answers = {};
  final List<XFile> _photos = [];
  List<Map<String, dynamic>>? _items;
  Object? _error;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  Future<void> _loadItems() async {
    final session = context.read<Session>();
    try {
      final path = widget.kind == 'check_out' ? '/host/stay-checklists' : '/customer/stay-checklists';
      final res = (await session.api.get(path) as Map).cast<String, dynamic>();
      final items = (res[widget.kind] as List).cast<Map>().map((m) => m.cast<String, dynamic>()).toList();
      setState(() {
        _items = items;
        for (final i in items) {
          _answers['${i['key']}'] = true;
        }
      });
    } catch (e) {
      setState(() => _error = e);
    }
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    final shot = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 80, maxWidth: 1600);
    if (shot != null) setState(() => _photos.add(shot));
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      await widget.submit(_answers, _notes.text.trim(), _photos);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _error != null
          ? ErrorRetry(message: errorText(_error!), onRetry: _loadItems)
          : items == null
              ? const SkeletonList(children: [
                  SkeletonText(lines: 2),
                  SizedBox(height: 8),
                  SkeletonRepeat(6, SkeletonTile(leading: 24, subtitles: 0, contentPadding: EdgeInsets.zero)),
                  SizedBox(height: 8),
                  SkeletonBox(height: 100),
                ])
              : ListView(padding: const EdgeInsets.all(16), children: [
                  Text(
                      widget.kind == 'check_in'
                          ? 'Untick anything that is not right. Your host and our team are told.'
                          : 'Untick anything that is not right. The guest and our team get a copy.',
                      style: const TextStyle(color: Brand.body)),
                  const SizedBox(height: 8),
                  for (final i in items)
                    CheckboxListTile(
                      value: _answers['${i['key']}'] ?? true,
                      onChanged: (v) => setState(() => _answers['${i['key']}'] = v ?? false),
                      title: Text('${i['label']}'),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                    ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _notes,
                    maxLines: 3,
                    maxLength: 2000,
                    decoration: const InputDecoration(labelText: 'Notes (optional)'),
                  ),
                  if (widget.maxPhotos > 0) ...[
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final p in _photos)
                        Chip(label: Text(p.name), onDeleted: () => setState(() => _photos.remove(p))),
                      if (_photos.length < widget.maxPhotos)
                        ActionChip(
                          avatar: const Icon(Icons.photo_camera_outlined, size: 18),
                          label: Text('Add photo (${_photos.length}/${widget.maxPhotos})'),
                          onPressed: _addPhoto,
                        ),
                    ]),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _sending ? null : _send,
                    child: Text(_sending
                        ? 'Sending…'
                        : widget.kind == 'check_in'
                            ? 'Confirm check-in'
                            : 'Record check-out'),
                  ),
                ]),
    );
  }
}

/// Check-in and check-out records on a booking screen.
class InspectionsView extends StatelessWidget {
  const InspectionsView({super.key, required this.inspections});
  final List<Map<String, dynamic>> inspections;

  @override
  Widget build(BuildContext context) {
    if (inspections.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final i in inspections)
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(i['kind'] == 'check_in' ? 'Check-in room check' : 'Check-out inspection',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(i['all_ok'] == true ? 'All in order' : 'Problems reported',
                  style: TextStyle(color: i['all_ok'] == true ? Brand.greenDeep : Brand.vault)),
              for (final c in (i['checklist'] as List? ?? const []).cast<Map>())
                Text('${c['ok'] == true ? '✓' : '✗'} ${c['label']}', style: const TextStyle(fontSize: 13)),
              if ((i['notes'] ?? '').toString().isNotEmpty) Text('Note: ${i['notes']}', style: const TextStyle(fontSize: 13)),
              if ((i['photos'] as List? ?? const []).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final url in (i['photos'] as List).cast<String>())
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.network(url, width: 72, height: 72, fit: BoxFit.cover),
                      ),
                  ]),
                ),
            ]),
          ),
        ),
    ]);
  }
}

/// The guest's ID (once, before the first booking) plus email and WhatsApp
/// number. Returns true when submitted.
class KycScreen extends StatefulWidget {
  const KycScreen({super.key});

  @override
  State<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends State<KycScreen> {
  Map<String, dynamic>? _info;
  Object? _error;
  String _type = 'aadhaar';
  XFile? _doc;
  final _email = TextEditingController();
  final _phone = TextEditingController();
  bool _whatsapp = true;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = (await context.read<Session>().api.get('/customer/kyc') as Map).cast<String, dynamic>();
      setState(() => _info = res);
    } catch (e) {
      setState(() => _error = e);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    final f = await ImagePicker().pickImage(source: source, imageQuality: 85, maxWidth: 2000);
    if (f != null) setState(() => _doc = f);
  }

  Future<void> _submit() async {
    if (_doc == null) {
      showSnack(context, 'Add a photo of your ID.', error: true);
      return;
    }
    setState(() => _sending = true);
    try {
      final session = context.read<Session>();
      await session.api.upload('/customer/kyc', fields: {
        'type': _type,
        if (_email.text.trim().isNotEmpty) 'email': _email.text.trim(),
        if (_phone.text.trim().isNotEmpty) 'phone': _phone.text.trim(),
        'whatsapp': _whatsapp ? '1' : '0',
      }, files: [
        UploadFile('document', _doc!.path)
      ]);
      await session.refreshAccount();
      if (mounted) {
        showSnack(context, 'Thanks! Your ID is submitted. You can book now.');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    return Scaffold(
      appBar: AppBar(title: const Text('Your ID')),
      body: _error != null
          ? ErrorRetry(message: errorText(_error!), onRetry: _load)
          : info == null
              ? const SkeletonList(children: [
                  SkeletonText(lines: 2),
                  SizedBox(height: 12),
                  SkeletonText(width: 150),
                  SizedBox(height: 16),
                  SkeletonRepeat(4, SkeletonTile(leading: 24, subtitles: 0, contentPadding: EdgeInsets.zero)),
                  SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: SkeletonBox.button()),
                    SizedBox(width: 8),
                    Expanded(child: SkeletonBox.button()),
                  ]),
                ])
              : ListView(padding: const EdgeInsets.all(16), children: [
                  const Text('Hosts welcome guests whose identity we have seen. Add one ID once; you can book straight after.'),
                  const SizedBox(height: 12),
                  Text('Status: ${const {'approved': 'Verified', 'pending': 'Submitted, being checked', 'rejected': 'Not accepted, upload again', 'missing': 'Not added yet'}[info['state']] ?? info['state']}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (info['state'] != 'approved') ...[
                    const SizedBox(height: 16),
                    for (final t in (info['types'] as List).cast<Map>())
                      RadioListTile<String>(
                        value: '${t['value']}',
                        groupValue: _type,
                        onChanged: (v) => setState(() => _type = v ?? _type),
                        title: Text('${t['label']}'),
                        subtitle: _type == t['value'] ? Text('${t['help']}', style: const TextStyle(fontSize: 12)) : null,
                        contentPadding: EdgeInsets.zero,
                      ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                          child: OutlinedButton.icon(
                              onPressed: () => _pick(ImageSource.camera),
                              icon: const Icon(Icons.photo_camera_outlined),
                              label: const Text('Take photo'))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: OutlinedButton.icon(
                              onPressed: () => _pick(ImageSource.gallery),
                              icon: const Icon(Icons.photo_library_outlined),
                              label: const Text('Choose photo'))),
                    ]),
                    if (_doc != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Added: ${_doc!.name}')),
                    if (info['needs_email'] == true) ...[
                      const SizedBox(height: 12),
                      TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(labelText: 'Email (invoices and booking details)')),
                    ],
                    if (info['needs_phone'] == true) ...[
                      const SizedBox(height: 12),
                      TextField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(labelText: 'WhatsApp number', hintText: '+919876543210')),
                    ],
                    CheckboxListTile(
                      value: _whatsapp,
                      onChanged: (v) => setState(() => _whatsapp = v ?? true),
                      title: const Text('Send my booking updates and invoices on WhatsApp too'),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                    ),
                    const SizedBox(height: 8),
                    FilledButton(onPressed: _sending ? null : _submit, child: Text(_sending ? 'Sending…' : 'Submit ID')),
                  ],
                ]),
    );
  }
}
