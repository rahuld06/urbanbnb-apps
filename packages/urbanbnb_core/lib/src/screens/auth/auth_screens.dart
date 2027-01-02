import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../state/session.dart';
import '../../state/social_auth.dart';
import '../../ui/hill_page.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// Sign in with email, Google or phone. Pops with `true` once signed in.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.title = 'Welcome back', this.subtitle, this.allowPop = true, this.footer});
  final String title;
  final String? subtitle;
  final bool allowPop;

  /// Shown under "Create an account" (the host app's partner sign-up).
  final Widget? footer;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _hide = true;
  ApiException? _error;

  Future<void> _done() async {
    if (!mounted) return;
    if (Navigator.of(context).canPop()) Navigator.of(context).pop(true);
  }

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _error = null);
    try {
      await context.read<Session>().login(_email.text, _password.text);
      await _done();
    } on ApiException catch (e) {
      setState(() => _error = e);
    }
  }

  Future<void> _google() async {
    try {
      final token = await SocialAuth.google();
      if (token == null || !mounted) return;
      await context.read<Session>().signInWithFirebaseToken(token);
      await _done();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        top: false,
        child: Form(
          key: _form,
          child: ListView(padding: EdgeInsets.zero, children: [
            HillHeader(
              title: widget.title,
              leading: widget.allowPop && Navigator.canPop(context) ? const BackButton() : null,
              height: 260,
              y: 0.86,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (widget.subtitle != null) ...[
                  Text(widget.subtitle!, style: TextStyle(color: context.muted)),
                ],
                const SizedBox(height: 24),
                if (SocialAuth.available) ...[
                  OutlinedButton.icon(
                    onPressed: _google,
                    icon: const Icon(Icons.g_mobiledata_rounded, size: 30),
                    label: const Text('Continue with Google'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await Navigator.push<bool>(
                          context, MaterialPageRoute(builder: (_) => const PhoneLoginScreen()));
                      if (ok == true) await _done();
                    },
                    icon: const Icon(Icons.phone_iphone_rounded),
                    label: const Text('Continue with phone number'),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Row(children: [
                      Expanded(child: Divider()),
                      Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('or', style: TextStyle(color: context.muted))),
                      Expanded(child: Divider()),
                    ]),
                  ),
                ],
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: InputDecoration(labelText: 'Email', errorText: _error?.field('email')),
                  validator: (v) => (v == null || !v.contains('@')) ? 'Enter your email address' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  obscureText: _hide,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: 'Password',
                    errorText: _error?.field('password'),
                    suffixIcon: IconButton(
                      icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                  validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
                  onFieldSubmitted: (_) => _login(),
                ),
                if (_error != null && _error!.fieldErrors.isEmpty) ...[
                  const SizedBox(height: 12),
                  Text(_error!.message, style: const TextStyle(color: Brand.danger)),
                ],
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotPasswordScreen())),
                    child: const Text('Forgot password?'),
                  ),
                ),
                const SizedBox(height: 4),
                BusyButton(label: 'Sign in', onPressed: _login),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Text('New to UrbanBnB?'),
                  TextButton(
                    onPressed: () async {
                      final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const RegisterScreen()));
                      if (ok == true) await _done();
                    },
                    child: const Text('Create an account'),
                  ),
                ]),
                if (widget.footer != null) widget.footer!,
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _hide = true;
  ApiException? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _error = null);
    try {
      await context.read<Session>().register(
            name: _name.text,
            email: _email.text,
            password: _password.text,
            phone: _phone.text,
          );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create your account')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(20), children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: 'Full name', errorText: _error?.field('name')),
              validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your name' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: 'Email', errorText: _error?.field('email')),
              validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Mobile number (optional)',
                hintText: '+919876543210',
                errorText: _error?.field('phone'),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              obscureText: _hide,
              decoration: InputDecoration(
                labelText: 'Password',
                helperText: 'At least 10 characters, with upper and lower case letters and a number.',
                helperMaxLines: 2,
                errorText: _error?.field('password'),
                errorMaxLines: 3,
                suffixIcon: IconButton(
                  icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
              validator: (v) => (v == null || v.length < 10) ? 'Use at least 10 characters' : null,
            ),
            if (_error != null && _error!.fieldErrors.isEmpty) ...[
              const SizedBox(height: 12),
              Text(_error!.message, style: const TextStyle(color: Brand.danger)),
            ],
            const SizedBox(height: 20),
            BusyButton(label: 'Create account', onPressed: _submit),
            const SizedBox(height: 12),
            Text('By creating an account you agree to the UrbanBnB terms and privacy policy.',
                style: TextStyle(color: context.muted, fontSize: 12)),
          ]),
        ),
      ),
    );
  }
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _email = TextEditingController();
  bool _sent = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset your password')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (_sent)
          const EmptyState(
            icon: Icons.mark_email_read_outlined,
            title: 'Check your email',
            message: 'If that address has an account, a reset link is on its way. It expires in an hour. '
                'Open it on this phone, set a new password, then sign in here.',
          )
        else ...[
          const Text('Enter the email you signed up with. We will send you a link to set a new password.'),
          const SizedBox(height: 16),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 20),
          BusyButton(
            label: 'Send reset link',
            onPressed: () async {
              try {
                await context.read<Session>().forgotPassword(_email.text);
                setState(() => _sent = true);
              } catch (e) {
                if (context.mounted) showSnack(context, errorText(e), error: true);
              }
            },
          ),
        ],
      ]),
    );
  }
}

class PhoneLoginScreen extends StatefulWidget {
  const PhoneLoginScreen({super.key, this.onIdToken, this.title = 'Sign in with phone', this.initialNumber});

  /// When set, the verified Firebase ID token goes here instead of signing in
  /// (used to verify the mobile number of an account that is already signed in).
  final Future<void> Function(String idToken)? onIdToken;
  final String title;
  final String? initialNumber;

  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen> {
  late final _phone = TextEditingController(text: widget.initialNumber ?? '+91');
  final _code = TextEditingController();
  String? _verificationId;
  int? _resendToken;
  bool _sending = false;
  bool _finishing = false;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  /// "98765 43210" or "098765..." becomes "+919876543210"; a full +CC number is kept.
  String _normalised() {
    var n = _phone.text.replaceAll(RegExp(r'[\s\-()]'), '');
    if (n.startsWith('00')) n = '+${n.substring(2)}';
    if (!n.startsWith('+')) {
      n = n.replaceFirst(RegExp(r'^0+'), '');
      if (n.length == 10) n = '+91$n';
    }
    return n;
  }

  Future<void> _finish(String idToken) async {
    if (_finishing) return; // auto-read and typed code can both arrive
    _finishing = true;
    try {
      final onIdToken = widget.onIdToken;
      if (onIdToken != null) {
        await onIdToken(idToken);
      } else {
        await context.read<Session>().signInWithFirebaseToken(idToken);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      _finishing = false;
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  Future<void> _send({bool resend = false}) async {
    final number = _normalised();
    if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(number)) {
      showSnack(context, 'Enter the number with country code, e.g. +919876543210', error: true);
      return;
    }
    _phone.text = number;
    setState(() => _sending = true);
    await SocialAuth.startPhone(
      phoneNumber: number,
      resendToken: resend ? _resendToken : null,
      onCodeSent: (id, token) {
        if (!mounted) return;
        setState(() {
          _verificationId = id;
          _resendToken = token;
          _sending = false;
        });
        if (resend) showSnack(context, 'A new code is on its way.');
      },
      onAutoVerified: _finish,
      onError: (m) {
        if (!mounted) return;
        setState(() => _sending = false);
        showSnack(context, m, error: true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (_verificationId == null) ...[
          const Text('We will text you a 6-digit code.'),
          const SizedBox(height: 16),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Mobile number'),
          ),
          const SizedBox(height: 20),
          BusyButton(label: _sending ? 'Sending…' : 'Send code', onPressed: _sending ? null : _send),
        ] else ...[
          Text('Enter the code sent to ${_phone.text}'),
          const SizedBox(height: 16),
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: const InputDecoration(labelText: '6-digit code'),
          ),
          const SizedBox(height: 12),
          BusyButton(
            label: 'Verify and continue',
            onPressed: () async {
              if (_code.text.trim().length != 6) {
                showSnack(context, 'Enter the 6-digit code from the SMS.', error: true);
                return;
              }
              try {
                final token = await SocialAuth.confirmSmsCode(_verificationId!, _code.text);
                if (token != null) await _finish(token);
              } catch (e) {
                if (context.mounted) showSnack(context, errorText(e), error: true);
              }
            },
          ),
          Row(children: [
            TextButton(
              onPressed: _sending ? null : () => _send(resend: true),
              child: Text(_sending ? 'Sending…' : 'Resend code'),
            ),
            const Spacer(),
            TextButton(onPressed: () => setState(() => _verificationId = null), child: const Text('Use a different number')),
          ]),
        ],
      ]),
    );
  }
}

/// Makes sure someone is signed in before an action. Returns true if they are.
Future<bool> requireSignIn(BuildContext context, {String? reason}) async {
  if (context.read<Session>().signedIn) return true;
  final ok = await Navigator.push<bool>(
    context,
    MaterialPageRoute(builder: (_) => LoginScreen(title: 'Sign in to continue', subtitle: reason)),
  );
  return ok == true;
}
