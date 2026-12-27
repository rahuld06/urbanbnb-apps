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
  Future<void>? _loading;

  /// The last tap on each heart the server has not answered yet.
  final Map<String, bool> _wanted = {};
  final Set<String> _removed = {};

  /// Bumps when the list of saved places has to be fetched again.
  int version = 0;

  bool contains(String id) => _ids.contains(id);

  /// Taken off the list since it was fetched, so the Saved tab can hide it at once.
  bool removed(String id) => _removed.contains(id);

  void _onSession() {
    if (session.signedIn != _wasSignedIn) {
      _wasSignedIn = session.signedIn;
      if (_wasSignedIn) {
        load();
      } else {
        _ids.clear();
        _removed.clear();
        version++;
        notifyListeners();
      }
    }
  }

  Future<void> load() => _loading = _load();

  Future<void> _load() async {
    if (!session.signedIn) return;
    try {
      final res = await session.api.get('/customer/wishlist/ids') as Map;
      _removed.clear();
      _ids
        ..clear()
        ..addAll((res['ids'] as List).map((e) => '$e'));
      _wanted.forEach(_show);
      version++;
      notifyListeners();
    } catch (_) {}
  }

  void _show(String id, bool saved) {
    saved ? _ids.add(id) : _ids.remove(id);
    saved ? _removed.remove(id) : _removed.add(id);
    notifyListeners();
  }

  /// The heart changes at once. If the server refuses, it goes back and the guest is told.
  Future<void> toggle(BuildContext context, String listingId) async {
    // The heart may be gone when the answer comes (a card on the Saved tab), so report on the page instead.
    final page = Navigator.of(context).context;
    if (!await requireSignIn(context, reason: 'Sign in to save places you like.')) return;
    // Just signed in: find out what is saved already, or this tap could undo it.
    await _loading;

    final sending = _wanted.containsKey(listingId);
    var server = _ids.contains(listingId);
    _wanted[listingId] = !server;
    _show(listingId, !server);
    if (sending) return; // the loop below sends the last tap when the server has answered the one before

    try {
      while (_wanted[listingId] != server) {
        final res = await session.api.post('/customer/wishlist/$listingId') as Map;
        server = res['saved'] == true;
      }
      _wanted.remove(listingId);
      if (server) {
        version++;
        notifyListeners();
      }
      if (page.mounted) showSnack(page, server ? 'Saved to your list.' : 'Removed from your list.');
    } catch (e) {
      _wanted.remove(listingId);
      _show(listingId, server);
      if (page.mounted) showSnack(page, errorText(e), error: true);
    }
  }

  @override
  void dispose() {
    session.removeListener(_onSession);
    super.dispose();
  }
}
