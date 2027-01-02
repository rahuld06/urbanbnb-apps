import 'package:flutter/material.dart';

import 'theme.dart';

enum IconTone { green, pine, clay, danger }

/// An icon on a soft coloured square.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.tone = IconTone.green});
  final IconData icon;
  final IconTone tone;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (bg, fg) = switch (tone) {
      IconTone.green => (Brand.wash, Brand.greenDeep),
      IconTone.pine => (const Color(0xFFE8F0EB), Brand.forest),
      IconTone.clay => (const Color(0xFFF8E9DF), Brand.clayDark),
      IconTone.danger => (const Color(0xFFFDF3F1), Brand.danger),
    };
    final onDark = switch (tone) {
      IconTone.green || IconTone.pine => const Color(0xFF5EE88A),
      IconTone.clay => const Color(0xFFE9A57C),
      IconTone.danger => const Color(0xFFFF9A8F),
    };
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
          color: dark ? onDark.withValues(alpha: 0.14) : bg, borderRadius: BorderRadius.circular(13)),
      child: Icon(icon, size: 21, color: dark ? onDark : fg),
    );
  }
}

/// Rows that belong together, in one card under an optional small heading.
class MenuGroup extends StatelessWidget {
  const MenuGroup(
      {super.key, this.title, this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 16), required this.children});
  final String? title;
  final EdgeInsets margin;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: margin,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Semantics(
                header: true,
                child: Text(title!,
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.primary, fontSize: 13, fontWeight: FontWeight.w700)),
              ),
            ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              for (final (i, c) in children.indexed) ...[if (i > 0) const Divider(height: 1), c],
            ]),
          ),
        ]),
      );
}

class MenuRow extends StatelessWidget {
  const MenuRow(this.icon, this.title,
      {super.key, this.subtitle, this.tone = IconTone.green, this.badge = 0, required this.onTap});
  final IconData icon;
  final String title;
  final String? subtitle;
  final IconTone tone;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        leading: Badge(isLabelVisible: badge > 0, label: Text('$badge'), child: IconTile(icon, tone: tone)),
        title: Text(title,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                color: tone == IconTone.danger && Theme.of(context).brightness == Brightness.light
                    ? Brand.danger
                    : null)),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: const Icon(Icons.chevron_right, size: 20),
        onTap: onTap,
      );
}

/// Rounds the top of the bottom menu and lifts it off the page.
class SoftNavBar extends StatelessWidget {
  const SoftNavBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const shape = BorderRadius.vertical(top: Radius.circular(22));
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: shape,
        boxShadow: [BoxShadow(color: Color(0x170E3626), blurRadius: 20, offset: Offset(0, -6))],
      ),
      child: ClipRRect(borderRadius: shape, child: child),
    );
  }
}
