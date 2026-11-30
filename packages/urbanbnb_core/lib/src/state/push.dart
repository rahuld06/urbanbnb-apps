// The server (FcmPush, HTTP v1) sends to FCM registration tokens. Newer
// firebase_messaging releases deprecate the token calls in favour of
// installation IDs; keep tokens until the server sender changes too.
// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../screens/messages/message_screens.dart';

/// Put on MaterialApp.scaffoldMessengerKey so a push that arrives while the app
/// is open is shown as a SnackBar (Android shows nothing on its own then).
final GlobalKey<ScaffoldMessengerState> pushMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Put on MaterialApp.navigatorKey so a tapped notification can open its screen.
final GlobalKey<NavigatorState> pushNavigatorKey = GlobalKey<NavigatorState>();

/// Default for [PushNotifications.onOpen]: a "new message" opens that conversation
/// (the server sends its address, …/messages/{thread}). Reading it there marks
/// the notification as read on the server.
void openFromNotification(String? type, String? url) {
  final id = RegExp(r'/messages/(\d+)').firstMatch(url ?? '')?.group(1);
  final nav = pushNavigatorKey.currentState;
  if (id == null || nav == null) return;
  nav.push(MaterialPageRoute(builder: (_) => ThreadScreen(threadId: int.parse(id))));
}

/// Runs in a background isolate. The system tray shows the notification itself
/// (the server always sends a `notification` block); this only has to exist.
@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {}

/// Push notifications for both apps.
///
/// After sign-in the device token is sent to POST /devices; Firebase token
/// refreshes are sent again; on sign-out the token is removed with
/// DELETE /devices while the API token is still valid. Everything here is
/// best-effort: push never blocks or breaks sign-in.
class PushNotifications {
  PushNotifications._();

  static StreamSubscription<String>? _refreshSub;
  static StreamSubscription<RemoteMessage>? _foregroundSub;
  static StreamSubscription<RemoteMessage>? _openedSub;
  static String? _token;

  /// Called when someone taps a notification, with its `type` and `url` data.
  static void Function(String? type, String? url)? onOpen = openFromNotification;

  static bool get _firebaseReady => Firebase.apps.isNotEmpty;

  /// Call once at start-up, after Firebase.initializeApp.
  static void init() {
    if (!_firebaseReady) return;
    try {
      FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
    } catch (_) {}
  }

  static Future<void> register(ApiClient api) async {
    if (!_firebaseReady || api.token == null) return;
    try {
      final fm = FirebaseMessaging.instance;
      final settings = await fm.requestPermission(alert: true, badge: true, sound: true);
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      _token = await fm.getToken();
      if (_token != null) await _send(api, _token!);

      _refreshSub ??= fm.onTokenRefresh.listen((t) {
        _token = t;
        if (api.token != null) _send(api, t);
      });
      _foregroundSub ??= FirebaseMessaging.onMessage.listen(_showInApp);
      _openedSub ??= FirebaseMessaging.onMessageOpenedApp.listen(_open);

      final initial = await fm.getInitialMessage(); // app was launched from a notification
      if (initial != null) _open(initial);
    } catch (e) {
      debugPrint('Push registration failed: $e');
    }
  }

  /// Call before /auth/logout, while the API token is still valid.
  static Future<void> unregister(ApiClient api) async {
    if (!_firebaseReady) return;
    try {
      final token = _token ?? await FirebaseMessaging.instance.getToken();
      if (token != null && api.token != null) await api.delete('/devices', {'token': token});
    } catch (_) {
      // The server also forgets tokens that Firebase reports as dead.
    }
    try {
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
    _token = null;
    await _refreshSub?.cancel();
    await _foregroundSub?.cancel();
    await _openedSub?.cancel();
    _refreshSub = null;
    _foregroundSub = null;
    _openedSub = null;
  }

  static Future<void> _send(ApiClient api, String token) async {
    try {
      await api.post('/devices', {
        'token': token,
        'platform': Platform.isIOS ? 'ios' : 'android',
      });
    } catch (e) {
      debugPrint('Push token upload failed: $e');
    }
  }

  static void _showInApp(RemoteMessage m) {
    final n = m.notification;
    if (n == null) return;
    final text = [n.title, n.body].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
    if (text.isEmpty) return;
    pushMessengerKey.currentState?.showSnackBar(SnackBar(
      content: Text(text),
      duration: const Duration(seconds: 6),
      action: onOpen == null ? null : SnackBarAction(label: 'Open', onPressed: () => _open(m)),
    ));
  }

  static void _open(RemoteMessage m) => onOpen?.call(m.data['type'] as String?, m.data['url'] as String?);
}
