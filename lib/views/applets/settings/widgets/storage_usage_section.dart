import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:canokey_console/views/layout/left_bar.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class StorageUsageSection extends StatefulWidget {
  const StorageUsageSection({super.key, required this.storage});

  final StorageUsage storage;

  @override
  State<StorageUsageSection> createState() => _StorageUsageSectionState();
}

class _StorageUsageSectionState extends State<StorageUsageSection> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final entries =
        widget.storage.applets.where((e) => e.logicalBytes > 0).toList()
          ..sort((a, b) => b.logicalBytes.compareTo(a.logicalBytes));
    final summary = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: _StorageSummary(
        storage: widget.storage,
        expanded: entries.isEmpty ? null : _expanded,
      ),
    );
    if (entries.isEmpty) return summary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _expanded,
          child: InkWell(
            borderRadius: ConsoleStyle.control,
            hoverColor: Theme.of(context).colorScheme.hover,
            onTap: () => setState(() => _expanded = !_expanded),
            child: summary,
          ),
        ),
        AnimatedSize(
          alignment: Alignment.topCenter,
          duration: ConsoleStyle.motion(
            context,
            const Duration(milliseconds: 180),
          ),
          curve: Curves.easeOut,
          child: _expanded ? _AppUsage(entries) : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _StorageSummary extends StatelessWidget {
  const _StorageSummary({required this.storage, required this.expanded});

  final StorageUsage storage;
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final used = storage.usedKiB;
    final total = storage.totalKiB;
    final ratio = total > 0 ? (used / total).clamp(0.0, 1.0) : null;
    final warning = ratio != null && ratio >= .8;
    final usedLabel = switch (ratio) {
      null => '$used KiB',
      > 0 && < .01 => '<1%',
      >= 1 => '100%',
      _ => '${used * 100 ~/ total}%',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(s.settingsStorageUsage, style: theme.textTheme.titleSmall),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Flexible(
                  child: Text(
                    s.settingsStorageUsed(usedLabel),
                    style: theme.textTheme.bodyMedium!.copyWith(
                      fontWeight: FontWeight.w600,
                      color: warning ? c.attention : c.link,
                    ),
                  ),
                ),
                if (expanded != null)
                  Icon(
                    expanded! ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                    size: 16,
                    color: c.onSurfaceVariant,
                  ),
              ],
            ),
          ],
        ),
        if (ratio != null) ...[
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              borderRadius: ConsoleStyle.control,
              color: warning ? c.attention : c.brand,
              backgroundColor: c.edge,
            ),
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                '$used / $total KiB',
                style: theme.textTheme.bodyMedium!.copyWith(
                  fontFamily: ConsoleStyle.mono,
                ),
              ),
              Text(
                s.settingsStorageFree('${(total - used).clamp(0, total)} KiB'),
                style: theme.textTheme.bodyMedium!.copyWith(
                  color: c.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (ratio >= .95)
            Row(
              spacing: 8,
              children: [
                Icon(LucideIcons.triangleAlert, size: 16, color: c.attention),
                Expanded(
                  child: Text(
                    ratio == 1 ? s.settingsStorageFull : s.settingsStorageLow,
                    style: theme.textTheme.bodyMedium!.copyWith(
                      color: c.attention,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ],
    );
  }
}

// App sizes are logical bytes. Compare them with each other, independently of
// the device's flash usage, which is reported in whole KiB.
class _AppUsage extends StatelessWidget {
  const _AppUsage(this.entries);

  final List<AppletStorageUsage> entries;

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kib = bytes / 1024;
    return '${kib.toStringAsFixed(kib >= 10 ? 0 : 1)} KiB';
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final destinations = {
      for (final app in ConsoleDestination.apps(s)) app.label: app,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(height: 1, color: c.outlineVariant),
          const SizedBox(height: 16),
          Text(s.settingsStorageApps, style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, box) {
              final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final width = box.maxWidth / scale;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final entry in entries)
                    _row(
                      context,
                      entry,
                      destinations[entry.name],
                      width,
                      scale,
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    AppletStorageUsage entry,
    ConsoleDestination? app,
    double width,
    double scale,
  ) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final s = S.of(context);
    final color = app == null ? c.muted : c.appIcon(app.route);
    final name = switch (entry.name) {
      'System' => s.settingsStorageSystem,
      'Admin' => s.settingsStorageAdmin,
      _ => entry.name,
    };
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        Icon(
          app?.icon ??
              (entry.name == 'System'
                  ? LucideIcons.cpu
                  : LucideIcons.settings2),
          size: 17,
          color: color,
        ),
        Flexible(child: Text(name, style: theme.textTheme.bodyMedium)),
      ],
    );
    final value = Text(
      _formatBytes(entry.logicalBytes),
      style: theme.textTheme.bodyMedium!.copyWith(
        fontFamily: ConsoleStyle.mono,
        fontSize: 14,
      ),
      textAlign: TextAlign.end,
    );
    final bar = FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: entry.logicalBytes / entries.first.logicalBytes,
      child: Container(
        height: 4,
        decoration: BoxDecoration(
          color: color,
          borderRadius: ConsoleStyle.control,
        ),
      ),
    );
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: width < 256
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  if (width < 200) ...[
                    label,
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: value,
                    ),
                  ] else
                    Row(
                      spacing: 8,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(child: label),
                        value,
                      ],
                    ),
                  bar,
                ],
              )
            : Row(
                spacing: 8,
                children: [
                  SizedBox(width: 108 * scale, child: label),
                  Expanded(child: bar),
                  SizedBox(width: 88 * scale, child: value),
                ],
              ),
      ),
    );
  }
}
