import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

/// PAN, legal name, date of birth, home address, photo ID and the host agreement.
/// Needed for tax deduction (TDS), invoices and the agreement before approval.
class LegalDetailsScreen extends StatefulWidget {
  const LegalDetailsScreen({super.key});

  @override
  State<LegalDetailsScreen> createState() => _LegalDetailsScreenState();
}

class _LegalDetailsScreenState extends State<LegalDetailsScreen> {
  final _legalName = TextEditingController();
  final _pan = TextEditingController();
  final _gstin = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _pincode = TextEditingController();
  final _idLast4 = TextEditingController();
  final _signature = TextEditingController();
  String _businessType = 'individual';
  String? _idType;
  DateTime? _dob;
  bool _agree = false;
  bool _filled = false;
  ApiException? _error;

  void _fill(Map d) {
    if (_filled) return;
    _filled = true;
    _legalName.text = '${d['legal_name'] ?? ''}';
    _gstin.text = '${d['gstin'] ?? ''}';
    _address.text = '${d['residence_address'] ?? ''}';
    _city.text = '${d['residence_city'] ?? ''}';
    _state.text = '${d['residence_state'] ?? ''}';
    _pincode.text = '${d['residence_pincode'] ?? ''}';
    _idLast4.text = '${d['id_number_last4'] ?? ''}';
    _businessType = '${d['business_type'] ?? 'individual'}';
    _idType = d['id_document_type']?.toString();
    _dob = d['date_of_birth'] != null ? DateTime.tryParse('${d['date_of_birth']}') : null;
  }

  Widget _field(TextEditingController c, String label, String key,
          {String? helper, TextInputType? keyboard, bool caps = false, int? maxLength}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          keyboardType: keyboard,
          maxLength: maxLength,
          textCapitalization: caps ? TextCapitalization.characters : TextCapitalization.words,
          decoration:
              InputDecoration(labelText: label, helperText: helper, errorText: _error?.field(key), counterText: ''),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final api = context.read<Session>().api;
    return Scaffold(
      appBar: AppBar(title: const Text('Tax and legal details')),
      body: AsyncView<Map>(
        load: () async => await api.get('/host/legal-details') as Map,
        builder: (context, d, reload) {
          _fill(d);
          final accepted = d['agreement_accepted_at'] != null;
          final idTypes = (d['id_types'] as Map).cast<String, dynamic>();
          final panLast4 = d['pan_last4']?.toString();
          return ListView(padding: const EdgeInsets.all(20), children: [
            const Text(
                'We need these by law to pay you and to deduct the right tax. They are kept private and only '
                'our verification team sees them.',
                style: TextStyle(color: Brand.muted)),
            const SectionTitle('You', padding: EdgeInsets.fromLTRB(0, 20, 0, 8)),
            _field(_legalName, 'Full name as on your PAN card', 'legal_name'),
            InkWell(
              onTap: () async {
                final now = DateTime.now();
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _dob ?? DateTime(now.year - 30),
                  firstDate: DateTime(1920),
                  lastDate: DateTime(now.year - 18, now.month, now.day),
                );
                if (picked != null) setState(() => _dob = picked);
              },
              child: InputDecorator(
                decoration: InputDecoration(labelText: 'Date of birth', errorText: _error?.field('date_of_birth')),
                child: Text(_dob == null ? 'Choose' : '${_dob!.day}/${_dob!.month}/${_dob!.year}'),
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'individual', label: Text('Individual')),
                ButtonSegment(value: 'proprietorship', label: Text('Sole proprietor')),
              ],
              selected: {_businessType},
              onSelectionChanged: (s) => setState(() => _businessType = s.first),
            ),
            const SectionTitle('Tax', padding: EdgeInsets.fromLTRB(0, 20, 0, 8)),
            _field(_pan, panLast4 == null ? 'PAN' : 'PAN (saved: ••••••$panLast4)', 'pan',
                caps: true,
                maxLength: 10,
                helper: panLast4 == null
                    ? 'Without a PAN, tax is deducted at 5% instead of 1%.'
                    : 'Leave empty to keep the saved PAN.'),
            _field(_gstin, 'GSTIN (optional)', 'gstin',
                caps: true, maxLength: 15, helper: 'Only if your homestay is GST-registered.'),
            const SectionTitle('Home address', padding: EdgeInsets.fromLTRB(0, 8, 0, 8)),
            _field(_address, 'House, street, area', 'residence_address'),
            _field(_city, 'City or town', 'residence_city'),
            _field(_state, 'State', 'residence_state'),
            _field(_pincode, 'PIN code', 'residence_pincode', keyboard: TextInputType.number, maxLength: 6),
            const SectionTitle('Photo ID', padding: EdgeInsets.fromLTRB(0, 8, 0, 8)),
            DropdownButtonFormField<String>(
              initialValue: idTypes.containsKey(_idType) ? _idType : null,
              decoration:
                  InputDecoration(labelText: 'ID you are uploading', errorText: _error?.field('id_document_type')),
              items: [for (final e in idTypes.entries) DropdownMenuItem(value: e.key, child: Text('${e.value}'))],
              onChanged: (v) => setState(() => _idType = v),
            ),
            const SizedBox(height: 12),
            _field(_idLast4, 'Last 4 digits of the ID number', 'id_number_last4',
                caps: true, maxLength: 4, helper: 'Only the last 4. We never store your full Aadhaar number.'),
            const SectionTitle('Host agreement', padding: EdgeInsets.fromLTRB(0, 8, 0, 8)),
            if (accepted)
              Text('Accepted on ${dateTime(DateTime.parse('${d['agreement_accepted_at']}').toLocal())}.',
                  style: const TextStyle(color: Brand.muted))
            else ...[
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _agree,
                onChanged: (v) => setState(() => _agree = v ?? false),
                title: const Text('I have read and accept the UrbanBnB host terms, and the details above are true.'),
                subtitle: _error?.field('agree') != null
                    ? Text(_error!.field('agree')!, style: const TextStyle(color: Brand.danger))
                    : const Text('Read them at urbanbnb.in/terms'),
              ),
              _field(_signature, 'Type your full name to sign', 'signature', helper: 'Must match your name as on PAN.'),
            ],
            if (_error != null && _error!.fieldErrors.isEmpty)
              Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!.message, style: const TextStyle(color: Brand.danger))),
            const SizedBox(height: 20),
            BusyButton(
              label: 'Save details',
              onPressed: () async {
                setState(() => _error = null);
                try {
                  await api.put('/host/legal-details', {
                    'legal_name': _legalName.text.trim(),
                    'business_type': _businessType,
                    if (_pan.text.trim().isNotEmpty) 'pan': _pan.text.trim().toUpperCase(),
                    'gstin': _gstin.text.trim().toUpperCase(),
                    'date_of_birth': _dob == null
                        ? null
                        : '${_dob!.year}-${_dob!.month.toString().padLeft(2, '0')}-${_dob!.day.toString().padLeft(2, '0')}',
                    'residence_address': _address.text.trim(),
                    'residence_city': _city.text.trim(),
                    'residence_state': _state.text.trim(),
                    'residence_pincode': _pincode.text.trim(),
                    'id_document_type': _idType,
                    'id_number_last4': _idLast4.text.trim().toUpperCase(),
                    if (!accepted) ...{'agree': _agree, 'signature': _signature.text.trim()},
                  });
                  if (context.mounted) {
                    showSnack(context, 'Tax and legal details saved.');
                    Navigator.pop(context);
                  }
                } on ApiException catch (e) {
                  setState(() => _error = e);
                }
              },
            ),
            const SizedBox(height: 24),
          ]);
        },
      ),
    );
  }
}
