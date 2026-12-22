import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The code from a https://urbanbnb.in/host?ref=CODE link, kept on the phone
/// until the host finishes signing up (which may be days and a restart later).
class SavedReferral {
  static const _key = 'host_referral_code';

  /// Bumped when a link arrives while the app is open, so an open form fills in.
  static final arrived = ValueNotifier<String?>(null);

  static String? codeFrom(Uri uri) {
    final code = (uri.queryParameters['ref'] ?? '').trim().toUpperCase();
    return RegExp(r'^[A-Z0-9]{6,16}$').hasMatch(code) ? code : null;
  }

  static Future<void> saveFrom(Uri uri) async {
    final code = codeFrom(uri);
    if (code == null) return;
    await (await SharedPreferences.getInstance()).setString(_key, code);
    arrived.value = code;
  }

  static Future<String?> read() async => (await SharedPreferences.getInstance()).getString(_key);

  static Future<void> clear() async {
    arrived.value = null;
    await (await SharedPreferences.getInstance()).remove(_key);
  }
}

/// Links opened while the app is running. Registered before runApp, so it
/// answers first and Flutter does not try to push "/host" as a screen.
class ReferralLinkObserver with WidgetsBindingObserver {
  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async {
    await SavedReferral.saveFrom(routeInformation.uri);
    return true;
  }
}
