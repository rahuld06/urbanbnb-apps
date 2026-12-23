import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import 'saved_referral.dart';

/// Optional referral code (UBNB… from a host, PART… from a partner), filled in
/// from a referral link and checked with the server while typing.
class ReferralCodeField extends StatefulWidget {
  const ReferralCodeField({super.key, required this.controller, this.errorText});
  final TextEditingController controller;

  /// What the server said when the form was sent.
  final String? errorText;

  @override
  State<ReferralCodeField> createState() => _ReferralCodeFieldState();
}

class _ReferralCodeFieldState extends State<ReferralCodeField> {
  Timer? _wait;
  String? _good;
  String? _bad;

  @override
  void initState() {
    super.initState();
    SavedReferral.arrived.addListener(_fromLink);
    SavedReferral.read().then((code) {
      if (mounted && code != null && widget.controller.text.isEmpty) _fill(code);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    SavedReferral.arrived.removeListener(_fromLink);
    super.dispose();
  }

  void _fromLink() {
    final code = SavedReferral.arrived.value;
    if (code != null) _fill(code);
  }

  void _fill(String code) {
    widget.controller.text = code;
    _check();
  }

  void _typed(String _) {
    _wait?.cancel();
    setState(() => _good = _bad = null);
    _wait = Timer(const Duration(milliseconds: 500), _check);
  }

  Future<void> _check() async {
    final code = widget.controller.text.trim();
    if (code.isEmpty) return;
    String? good, bad;
    try {
      final res = await context.read<Session>().api.get('/referrals/validate/${Uri.encodeComponent(code)}') as Map;
      good = '${res['message']}';
    } on ApiException catch (e) {
      if (!e.isValidation) return; // offline or busy: checked again when the form is sent
      bad = e.message;
    }
    // An older answer must not overwrite the one for what is typed now.
    if (mounted && code == widget.controller.text.trim()) {
      setState(() {
        _good = good;
        _bad = bad;
      });
    }
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: widget.controller,
        onChanged: _typed,
        textCapitalization: TextCapitalization.characters,
        autocorrect: false,
        decoration: InputDecoration(
          labelText: 'Referral code (optional)',
          hintText: 'UBNB8X4K or PART9K2A',
          helperText: _good,
          helperStyle: const TextStyle(color: Brand.greenDeep, fontWeight: FontWeight.w600),
          errorText: _bad ?? (_good == null ? widget.errorText : null),
          errorMaxLines: 3,
        ),
      );
}
