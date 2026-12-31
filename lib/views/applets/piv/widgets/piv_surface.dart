import 'dart:async';

import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:flutter/material.dart';

abstract final class PivStyle {
  static Color danger(BuildContext context) =>
      Theme.of(context).colorScheme.error;
  static Color ink(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface;
  static Color muted(BuildContext context) =>
      Theme.of(context).colorScheme.onSurfaceVariant;
  static Color border(BuildContext context) =>
      Theme.of(context).colorScheme.outlineVariant;
  static Color soft(BuildContext context) =>
      Theme.of(context).colorScheme.surfaceContainer;
  static Color surface(BuildContext context) =>
      Theme.of(context).colorScheme.surface;
  static TextStyle text(
    BuildContext context,
    double size, {
    bool bold = false,
    bool secondary = false,
  }) => Theme.of(context).textTheme.bodyMedium!.copyWith(
    fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
    fontSize: size < 13 ? 13 : size,
    height: 1.4,
    color: secondary ? muted(context) : ink(context),
    letterSpacing: 0,
  );

  static TextStyle monospace(BuildContext context, double size) =>
      text(context, size).copyWith(fontFamily: ConsoleStyle.mono);
}

class PivSurface extends StatelessWidget {
  const PivSurface({
    super.key,
    required this.child,
    this.danger = false,
    this.padding = EdgeInsets.zero,
    this.tinted = false,
  });
  final Widget child;
  final bool danger;
  final bool tinted;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Material(
    color: danger
        ? Theme.of(context).colorScheme.errorContainer
        : tinted
        ? PivStyle.soft(context)
        : Colors.transparent,
    borderRadius: ConsoleStyle.card,
    child: Padding(padding: padding, child: child),
  );
}

class PivStatus extends StatelessWidget {
  const PivStatus(
    this.label, {
    super.key,
    this.active = true,
    this.danger = false,
    this.pill = true,
  });
  final String label;
  final bool active, danger, pill;
  @override
  Widget build(BuildContext context) {
    final color = danger
        ? PivStyle.danger(context)
        : active
        ? Theme.of(context).colorScheme.primary
        : PivStyle.muted(context);
    return Container(
      padding: pill
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 4)
          : EdgeInsets.zero,
      decoration: pill
          ? BoxDecoration(
              color: color.withValues(alpha: .10),
              borderRadius: ConsoleStyle.control,
            )
          : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              label,
              style: PivStyle.text(
                context,
                12,
                bold: true,
              ).copyWith(color: pill ? color : PivStyle.ink(context)),
            ),
          ),
        ],
      ),
    );
  }
}

class PivSectionHeader extends StatelessWidget {
  const PivSectionHeader({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.trailing,
  });
  final IconData icon;
  final String title;
  final String? description;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 19, color: Theme.of(context).colorScheme.certificate),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: PivStyle.text(context, 17, bold: true)),
            if (description != null) ...[
              const SizedBox(height: 3),
              Text(
                description!,
                style: PivStyle.text(context, 12, secondary: true),
              ),
            ],
          ],
        ),
      ),
      if (trailing != null) ...[const SizedBox(width: 16), trailing!],
    ],
  );
}

class PivButton extends StatelessWidget {
  const PivButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
    this.danger = false,
    this.compact = false,
    this.plain = false,
    this.width = 120,
  });
  final String label;
  final FutureOr<void> Function()? onPressed;
  final IconData? icon;
  final bool primary, danger, compact, plain;
  final double? width;
  @override
  Widget build(BuildContext context) {
    final compactMac =
        compact && Theme.of(context).platform == TargetPlatform.macOS;
    final foreground = danger
        ? PivStyle.danger(context)
        : primary
        ? Theme.of(context).colorScheme.onPrimary
        : plain
        ? Theme.of(context).colorScheme.link
        : Theme.of(context).colorScheme.onSecondaryContainer;
    return SizedBox(
      width: width,
      child: TextButton(
        onPressed: onPressed == null || AppDialogSurface.isBusy(context)
            ? null
            : () => AppDialogSurface.run(context, onPressed!),
        style: TextButton.styleFrom(
          foregroundColor: foreground,
          disabledForegroundColor: PivStyle.muted(context)
              .withValues(alpha: .55),
          backgroundColor: danger || plain
              ? Colors.transparent
              : primary
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.secondaryContainer,
          minimumSize: const Size(48, 40),

          visualDensity: VisualDensity.standard,
          padding: EdgeInsets.symmetric(
            horizontal: plain
                ? 8
                : compact
                ? 12
                : 16,
            vertical: compactMac ? 0 : 4,
          ),
          tapTargetSize: MaterialTapTargetSize.padded,
          shape: const RoundedRectangleBorder(
            borderRadius: ConsoleStyle.control,
          ),
          textStyle: PivStyle.text(context, 14, bold: primary),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: plain
              ? MainAxisAlignment.start
              : MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16),
              const SizedBox(width: 9),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: plain ? TextAlign.start : TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PivDialog extends StatelessWidget {
  const PivDialog({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => AppDialogSurface(child: child);
}
