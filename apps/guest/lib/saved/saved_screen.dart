import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:urbanbnb_core/urbanbnb_core.dart';

import '../explore/explore_screen.dart';
import '../state/wishlist.dart';

class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    // Rebuild whenever a heart is toggled anywhere, and reload when a place was added.
    final wishlist = context.watch<Wishlist>();

    return HillPage(
      header: HillHeader(title: 'Saved stays'),
      body: !session.signedIn
          ? EmptyState(
              icon: Icons.favorite_border_rounded,
              title: 'Save places you love',
              message: 'Tap the heart on any stay to keep it here.',
              action: FilledButton(onPressed: () => requireSignIn(context), child: const Text('Sign in')),
            )
          : AsyncView<List<Listing>>(
              skeleton: SkeletonList(
                separator: const SizedBox(height: 20),
                children: List.filled(3, const ListingCardSkeleton()),
              ),
              key: ValueKey('${wishlist.version}-${session.account?.id}'),
              load: () async => PageResult.parse(await session.api.get('/customer/wishlist'), Listing.new).items,
              builder: (context, all, reload) {
                final items = all.where((l) => !wishlist.removed(l.id)).toList();
                return items.isEmpty
                  ? const EmptyState(
                      icon: Icons.favorite_border_rounded,
                      title: 'Nothing saved yet',
                      message: 'Tap the heart on any stay to keep it here.')
                  : RefreshIndicator(
                      onRefresh: reload,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 20),
                        itemBuilder: (_, i) => ListingCard(listing: items[i]),
                      ).softEntrance(context),
                    );
              },
            ),
    );
  }
}
