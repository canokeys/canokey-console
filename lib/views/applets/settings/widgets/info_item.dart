import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// A label and its value stay together. A disclosure opens one action,
/// while a copyable value has no disclosure or nested tap target.
class InfoItem extends StatelessWidget {
  final String title, value;
  final GestureTapCallback? onTap;
  final bool monospace, description, danger, copyable;

  const InfoItem({
    super.key,
    required this.title,
    this.value = '',
    this.onTap,
    this.monospace = false,
    this.description = false,
    this.danger = false,
    this.copyable = true,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = t.colorScheme;
    final label = Text(
      title,
      style: t.textTheme.bodyLarge!.copyWith(
        color: danger ? c.error : c.onSurface,
        fontWeight: description ? FontWeight.w500 : null,
      ),
    );
    final detail = Text(
      value,
      style: t.textTheme.bodyMedium!.copyWith(
        fontFamily: monospace ? ConsoleStyle.mono : null,
        fontSize: 14,
        color: c.onSurfaceVariant,
      ),
    );
    final content = ConstrainedBox(
      constraints: BoxConstraints(minHeight: description ? 60 : 48),
      child: Padding(
        padding: ConsoleStyle.rowInset,
        child: Row(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  if (value.isEmpty) return label;
                  final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                  if (description ||
                      box.maxWidth < 248 * scale ||
                      monospace && value.length > 24) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [label, detail],
                    );
                  }
                  return Row(
                    spacing: 16,
                    children: [
                      SizedBox(
                        width: (box.maxWidth * .41).clamp(96.0, 176 * scale),
                        child: label,
                      ),
                      Expanded(child: detail),
                    ],
                  );
                },
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 12),
              Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: c.onSurfaceVariant,
              ),
            ],
          ],
        ),
      ),
    );
    final action =
        onTap ??
        (copyable && value.isNotEmpty ? () => Prompts.copyText(value) : null);
    if (action == null) return content;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: action,
        borderRadius: ConsoleStyle.control,
        hoverColor: c.hover,
        child: content,
      ),
    );
  }
}
