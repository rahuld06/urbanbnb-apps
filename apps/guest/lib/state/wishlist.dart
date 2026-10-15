import 'package:flutter/material.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

/// Which listings the guest has saved, so every heart icon agrees.
class Wishlist extends ChangeNotifier {
  Wishlist(this.session) {
    session.addListener(_onSession);
  }

  final Session session;
  final Set<String> _ids = {};
  bool _wasSignedIn = false;

  /// Bumps on every change, so lists showing saved places know to reload.
  int version = 0;

  @override
  void notifyListeners() {
    version++;
    super.notifyListeners();
  }

  bool contains(String id) => _ids.contains(id);

  void _onSession() {
    if (session.signedIn != _wasSignedIn) {
      _wasSignedIn = session.signedIn;
      if (_wasSignedIn) {
        load();
      } else {
        _ids.clear();
        notifyListeners();
      }
    }
  }

  Future<void> load() async {
    if (!session.signedIn) return;
    try {
      final res = await session.api.get('/customer/wishlist/ids') as Map;
      _ids
        ..clear()
        ..addAll((res['ids'] as List).map((e) => '$e'));
      notifyListeners();
    } catch (_) {}
  }

  Future<void> toggle(BuildContext context, String listingId) async {
    if (!await requireSignIn(context, reason: 'Sign in to save places you like.')) return;
    final was = _ids.contains(listingId);
    was ? _ids.remove(listingId) : _ids.add(listingId);
    notifyListeners();
    try {
      final res = await session.api.post('/customer/wishlist/$listingId') as Map;
      final saved = res['saved'] == true;
      saved ? _ids.add(listingId) : _ids.remove(listingId);
      notifyListeners();
      if (context.mounted) showSnack(context, saved ? 'Saved to your list.' : 'Removed from your list.');
    } catch (e) {
      was ? _ids.add(listingId) : _ids.remove(listingId);
      notifyListeners();
      if (context.mounted) showSnack(context, errorText(e), error: true);
    }
  }

  @override
  void dispose() {
    session.removeListener(_onSession);
    super.dispose();
  }
}
