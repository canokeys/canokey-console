import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:flutter/material.dart';

abstract final class AppletStyle {
  static Color border(BuildContext context) =>
      Theme.of(context).colorScheme.outlineVariant;
  static Color soft(BuildContext context) =>
      Theme.of(context).colorScheme.surfaceContainer;
  static Color surface(BuildContext context) =>
      Theme.of(context).colorScheme.surface;
}

class AppletPanel extends StatelessWidget {
  const AppletPanel({
    super.key,
    this.header,
    this.padding = ConsoleStyle.inset,
    required this.child,
  });

  final Widget? header;
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: AppletStyle.surface(context),
    borderRadius: ConsoleStyle.card,
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (header != null) ...[header!],
        Padding(padding: padding, child: child),
      ],
    ),
  );
}

class AppletSectionCard extends StatelessWidget {
  const AppletSectionCard({
    super.key,
    required this.title,
    required this.child,
    this.padding = EdgeInsets.zero,
  });
  final String title;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      ),
      const SizedBox(height: 8),
      Padding(padding: padding, child: child),
    ],
  );
}

/// Device and list states share the same leading edge as the page tools.
class AppStatus extends StatelessWidget {
  const AppStatus({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.action,
    this.footer,
    this.color,
  });
  final IconData icon;
  final String title;
  final String? description;
  final Widget? action, footer;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 24, color: color ?? t.colorScheme.info),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(title, style: t.textTheme.titleLarge),
                    ),
                  ),
                ],
              ),
              if (description != null) ...[
                const SizedBox(height: 12),
                Text(
                  description!,
                  style: t.textTheme.bodyLarge!.copyWith(
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (action != null) ...[const SizedBox(height: 20), action!],
              if (footer != null) ...[const Divider(height: 56), footer!],
            ],
          ),
        ),
      ),
    );
  }
}
