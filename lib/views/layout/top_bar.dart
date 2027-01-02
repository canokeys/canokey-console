import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    this.actions,
    this.title = '',
    this.drawer = false,
    this.compact = false,
  });
  final Widget? actions;
  final String title;
  final bool drawer, compact;

  @override
  Widget build(BuildContext context) {
    if (!drawer && title.isEmpty && actions == null) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    return Padding(
      padding: drawer
          ? const EdgeInsets.fromLTRB(12, 8, 12, 12)
          : EdgeInsets.only(top: 28, bottom: compact ? 6 : 22),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            if (drawer)
              IconButton(
                tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
                onPressed: Scaffold.of(context).openDrawer,
                icon: const Icon(LucideIcons.menu),
              ),
            if (drawer) const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: drawer
                      ? theme.textTheme.titleLarge
                      : theme.textTheme.headlineMedium,
                ),
              ),
            ),
            ?actions,
          ],
        ),
      ),
    );
  }
}

class TopBarRefreshButton extends StatelessWidget {
  final Future<void> Function() onPressed;
  const TopBarRefreshButton({super.key, required this.onPressed});
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
    onPressed: onPressed,
    style: IconButton.styleFrom(minimumSize: const Size(48, 40)),
    visualDensity: VisualDensity.standard,
    icon: const Icon(LucideIcons.refreshCw, size: 18),
  );
}
