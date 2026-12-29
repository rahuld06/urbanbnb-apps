import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/api_client.dart';
import '../config.dart';
import '../models/models.dart';
import 'push.dart';
import 'social_auth.dart';

/// Who is signed in, their token, and the shared pick-lists (meta).
/// One instance per app, provided at the root.
class Session extends ChangeNotifier {
  Session({required this.appName, this.hostApp = false, ApiClient? api}) : api = api ?? ApiClient() {
    this.api.onUnauthorized = _handleUnauthorized;
  }

  /// Shown to the server as the device name, e.g. "UrbanBnB Host · android".
  final String appName;

  /// The host app, used by hosts and freelancer partners: they have their own support inbox.
  final bool hostApp;
  final ApiClient api;
  final _storage = const FlutterSecureStorage();
  static const _tokenKey = 'urbanbnb_token';

  Account? account;
  Meta? meta;
  Map<String, dynamic> _appConfig = const {};
  bool ready = false;

  bool get signedIn => api.token != null && account != null;

  String get supportEmail {
    final email = _appConfig[hostApp ? 'host_support_email' : 'guest_support_email']?.toString() ?? '';
    if (email.isNotEmpty) return email;
    return hostApp ? AppConfig.hostSupportEmailFallback : AppConfig.guestSupportEmailFallback;
  }

  /// Set by the admin on the server; the fallbacks are used until it answers.
  String get payoutTiming => _appConfig['payout_timing']?.toString() ?? '24 hours after check-out';
  String get problemReportHours => _appConfig['problem_report_hours']?.toString() ?? '24';
  String get hostResponseHours => _appConfig['host_response_hours']?.toString() ?? '24';

  String get _device => '$appName · ${Platform.operatingSystem}';

  /// Restores a saved token and loads meta. Never throws.
  Future<void> start() async {
    try {
      api.token = await _storage.read(key: _tokenKey);
    } catch (_) {
      api.token = null;
    }
    await Future.wait([loadMeta(), loadAppConfig(), if (api.token != null) refreshAccount(silent: true)]);
    ready = true;
    notifyListeners();
    if (signedIn) unawaited(PushNotifications.register(api));
  }

  Future<void> loadMeta() async {
    try {
      meta = Meta((await api.get('/meta') as Map).cast<String, dynamic>());
    } catch (_) {
      meta ??= Meta(const {});
    }
    notifyListeners();
  }

  Future<void> loadAppConfig() async {
    try {
      _appConfig = (await api.get('/app-config') as Map).cast<String, dynamic>();
    } catch (_) {
      return; // the built-in addresses stay
    }
    notifyListeners();
  }

  Future<void> refreshAccount({bool silent = false}) async {
    try {
      account = Account((await api.get('/account') as Map).cast<String, dynamic>());
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await _clear();
      } else if (!silent) {
        rethrow;
      }
    } catch (_) {
      if (!silent) rethrow;
    }
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final res = await api.post('/auth/login', {'email': email.trim(), 'password': password, 'device_name': _device});
    await _accept(res);
  }

  Future<void> register({required String name, required String email, required String password, String? phone}) async {
    final res = await api.post('/auth/register', {
      'name': name.trim(),
      'email': email.trim(),
      'password': password,
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      'device_name': _device,
    });
    await _accept(res);
  }

  /// Google or phone sign-in: Firebase proves identity, the server issues our token.
  Future<Map<String, dynamic>> signInWithFirebaseToken(String idToken) async {
    final res = (await api.post('/auth/firebase', {'id_token': idToken, 'device_name': _device}) as Map)
        .cast<String, dynamic>();
    await _accept(res);
    return res;
  }

  /// Freelancer partner sign-up. The server answers with a token for the new partner account.
  Future<void> registerPartner(Map<String, dynamic> details) async {
    await _accept(await api.post('/partner/register', {...details, 'device_name': _device}));
  }

  Future<void> forgotPassword(String email) => api.post('/auth/forgot-password', {'email': email.trim()});

  /// New token with the current role's abilities (after becoming a host).
  Future<void> refreshToken() async {
    final res = await api.post('/auth/refresh');
    await _accept(res);
  }

  Future<void> logout() async {
    // Stop alerts to this phone while the API token still works.
    await PushNotifications.unregister(api);
    try {
      await api.post('/auth/logout');
    } catch (_) {}
    await SocialAuth.signOut(); // so the next Google sign-in offers the account picker again
    await _clear();
    notifyListeners();
  }

  Future<void> _accept(dynamic res) async {
    final token = (res as Map)['token']?.toString();
    if (token == null) throw ApiException('Sign-in failed. Please try again.');
    api.token = token;
    try {
      await _storage.write(key: _tokenKey, value: token);
    } catch (_) {}
    await refreshAccount();
    // Fire and forget: the permission prompt must never hold up sign-in.
    unawaited(PushNotifications.register(api));
  }

  Future<void> _clear() async {
    api.token = null;
    account = null;
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {}
  }

  void _handleUnauthorized() {
    if (api.token == null) return;
    _clear().then((_) => notifyListeners());
  }
}
