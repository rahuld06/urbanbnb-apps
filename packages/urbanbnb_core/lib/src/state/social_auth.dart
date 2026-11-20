import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../api/api_client.dart';
import '../config.dart';
import 'push.dart';

/// Google and phone sign-in through Firebase. Optional: if the app was built
/// without Firebase configured (no `flutterfire configure` yet), [available]
/// is false and the sign-in screens simply hide these buttons.
///
/// The flow matches the website: Firebase proves who the person is, then the
/// Firebase ID token goes to POST /auth/firebase, which checks it against the
/// same Firebase project and returns our own API token.
class SocialAuth {
  SocialAuth._();

  static bool available = false;

  // On iOS the client ID comes from firebase_options / Info.plist; serverClientId
  // is what makes Android return an ID token for Firebase.
  static final GoogleSignIn _google = GoogleSignIn(
    scopes: const ['email'],
    serverClientId: AppConfig.googleWebClientId,
  );

  /// Call once at start-up with the options from lib/firebase_options.dart.
  static Future<void> init(FirebaseOptions? Function() options) async {
    try {
      final o = options();
      if (o == null) return;
      await Firebase.initializeApp(options: o);
      available = true;
      PushNotifications.init();
    } catch (e) {
      debugPrint('Google/phone sign-in disabled: Firebase did not start ($e)');
      available = false;
    }
  }

  /// Returns a Firebase ID token for the server, or null if the person cancelled.
  /// Throws an [ApiException] with a readable message on any failure.
  static Future<String?> google() async {
    try {
      // Like the website's popup, always let the person choose the account.
      await _google.signOut().catchError((_) => null);
      final account = await _google.signIn();
      if (account == null) return null;
      final auth = await account.authentication;
      if (auth.idToken == null) {
        throw ApiException(
            'Google did not return an ID token. The app\'s Web client ID is missing from google-services.json.',
            code: 'NO_ID_TOKEN');
      }
      final credential = GoogleAuthProvider.credential(idToken: auth.idToken, accessToken: auth.accessToken);
      final result = await FirebaseAuth.instance.signInWithCredential(credential);
      return await result.user?.getIdToken(true);
    } catch (e) {
      final error = describe(e, google: true);
      if (error.code == 'CANCELLED') return null; // closing the picker is not an error
      throw error;
    }
  }

  /// Starts phone sign-in. [onCodeSent] receives a verification id (and a resend
  /// token for [resendToken]) to pass to [confirmSmsCode]. On Android the code may
  /// be read automatically, in which case [onAutoVerified] gets the ID token.
  static Future<void> startPhone({
    required String phoneNumber,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(String idToken) onAutoVerified,
    required void Function(String message) onError,
    int? resendToken,
  }) async {
    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        timeout: const Duration(seconds: 60),
        forceResendingToken: resendToken,
        verificationCompleted: (credential) async {
          try {
            final r = await FirebaseAuth.instance.signInWithCredential(credential);
            final token = await r.user?.getIdToken(true);
            if (token != null) onAutoVerified(token);
          } catch (e) {
            onError(describe(e).message);
          }
        },
        verificationFailed: (e) => onError(describe(e).message),
        codeSent: (verificationId, token) => onCodeSent(verificationId, token),
        codeAutoRetrievalTimeout: (_) {},
      );
    } catch (e) {
      onError(describe(e).message);
    }
  }

  static Future<String?> confirmSmsCode(String verificationId, String code) async {
    try {
      final credential = PhoneAuthProvider.credential(verificationId: verificationId, smsCode: code.trim());
      final r = await FirebaseAuth.instance.signInWithCredential(credential);
      return await r.user?.getIdToken(true);
    } catch (e) {
      throw describe(e);
    }
  }

  /// Ends the Firebase and Google sessions too, so the next sign-in starts fresh.
  static Future<void> signOut() async {
    if (!available) return;
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    try {
      await _google.signOut();
    } catch (_) {}
  }

  /// Turns Firebase and Google errors into messages a person can act on, and
  /// names the setup problem when the cause is configuration rather than the user.
  static ApiException describe(Object e, {bool google = false}) {
    if (e is ApiException) return e;
    debugPrint('Social sign-in failed: $e');

    const setup = 'Sign-in is not set up for this version of the app yet. '
        'Please use email and password for now.';

    if (e is FirebaseAuthException) {
      final message = switch (e.code) {
        'invalid-phone-number' => 'That number does not look right. Use the country code, e.g. +919876543210.',
        'invalid-verification-code' => 'That code did not work. Check it and try again.',
        'session-expired' || 'code-expired' => 'That code has expired. Tap "Resend code" for a new one.',
        'too-many-requests' => 'Too many attempts from this phone. Please wait a while and try again.',
        'quota-exceeded' => 'We cannot send more codes right now. Please try again later.',
        'network-request-failed' => 'No internet connection. Check it and try again.',
        'user-disabled' => 'This account has been disabled.',
        'account-exists-with-different-credential' =>
          'This email already uses another sign-in method. Sign in with email and password.',
        // App not registered with Firebase: SHA-1/SHA-256 missing, wrong package, or Play Integrity off.
        'app-not-authorized' || 'invalid-app-credential' || 'missing-client-identifier' ||
        'captcha-check-failed' || 'missing-app-credential' || 'operation-not-allowed' ||
        'invalid-api-key' || 'app-not-verified' => setup,
        _ => e.message ?? 'Sign-in failed. Please try again.',
      };
      return ApiException(message, code: e.code);
    }

    if (e is PlatformException) {
      // google_sign_in: "10" / sign_in_failed with ApiException: 10 = DEVELOPER_ERROR,
      // i.e. this APK's signing SHA-1 is not registered for the package in Firebase.
      final details = '${e.code} ${e.message ?? ''}';
      if (details.contains('ApiException: 10') || e.code == '10' || details.contains('DEVELOPER_ERROR')) {
        return ApiException(setup, code: 'GOOGLE_DEVELOPER_ERROR');
      }
      if (details.contains('ApiException: 7') || e.code == 'network_error') {
        return ApiException('No internet connection. Check it and try again.', code: 'NETWORK');
      }
      if (details.contains('ApiException: 12501') || e.code == 'sign_in_canceled') {
        return ApiException('Sign-in was cancelled.', code: 'CANCELLED');
      }
      return ApiException(google ? 'Google sign-in failed. Please try again.' : 'Sign-in failed. Please try again.',
          code: e.code);
    }

    return ApiException('Sign-in failed. Please try again.');
  }
}
