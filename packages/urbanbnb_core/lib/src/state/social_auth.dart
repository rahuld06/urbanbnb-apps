import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'push.dart';

/// Google and phone sign-in through Firebase. Optional: if the app was built
/// without Firebase configured (no `flutterfire configure` yet), [available]
/// is false and the sign-in screens simply hide these buttons.
class SocialAuth {
  SocialAuth._();

  static bool available = false;

  /// Call once at start-up with the options from lib/firebase_options.dart.
  static Future<void> init(FirebaseOptions? Function() options) async {
    try {
      final o = options();
      if (o == null) return;
      await Firebase.initializeApp(options: o);
      available = true;
      PushNotifications.init();
    } catch (_) {
      available = false;
    }
  }

  /// Returns a Firebase ID token for the server, or null if the person cancelled.
  static Future<String?> google() async {
    final account = await GoogleSignIn(scopes: const ['email']).signIn();
    if (account == null) return null;
    final auth = await account.authentication;
    final credential = GoogleAuthProvider.credential(idToken: auth.idToken, accessToken: auth.accessToken);
    final result = await FirebaseAuth.instance.signInWithCredential(credential);
    return result.user?.getIdToken(true);
  }

  /// Starts phone sign-in. [onCodeSent] receives a verification id to pass to [confirmSmsCode].
  /// On Android the code may be read automatically, in which case [onAutoVerified] gets the ID token.
  static Future<void> startPhone({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
    required void Function(String idToken) onAutoVerified,
    required void Function(String message) onError,
  }) async {
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (credential) async {
        try {
          final r = await FirebaseAuth.instance.signInWithCredential(credential);
          final token = await r.user?.getIdToken(true);
          if (token != null) onAutoVerified(token);
        } catch (e) {
          onError('$e');
        }
      },
      verificationFailed: (e) => onError(e.message ?? 'Could not send the code.'),
      codeSent: (verificationId, _) => onCodeSent(verificationId),
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  static Future<String?> confirmSmsCode(String verificationId, String code) async {
    final credential = PhoneAuthProvider.credential(verificationId: verificationId, smsCode: code.trim());
    final r = await FirebaseAuth.instance.signInWithCredential(credential);
    return r.user?.getIdToken(true);
  }

  static Future<void> signOut() async {
    if (!available) return;
    try {
      await FirebaseAuth.instance.signOut();
      await GoogleSignIn().signOut();
    } catch (_) {}
  }
}
