import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/localization/hints.dart';
import 'package:canokey_console/helper/theme/admin_theme.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/lucide_icons.dart';
import 'package:flutter/material.dart';

class ReaderSelector extends StatelessWidget {
  const ReaderSelector({super.key, required this.condensed});

  final bool condensed;

  @override
  Widget build(BuildContext context) {
    final readers = SmartCard.readers;
    final s = S.of(context);
    final bar = AdminTheme.theme.leftBarTheme;
    final dark =
        ThemeData.estimateBrightnessForColor(bar.background) == Brightness.dark;
    final ink = dark ? Colors.white : bar.onBackground;
    final muted = dark ? const Color(0xffc2cbd6) : const Color(0xff515e6b);
    final accent = dark ? const Color(0xff62e4c3) : const Color(0xff006a55);
    final error = dark ? const Color(0xffffb58a) : const Color(0xffa13d00);
    final radius = BorderRadius.circular(10);
    final border = BorderSide(color: ink.withValues(alpha: .16));

    Widget option(String? name) {
      final selected = name == readers.selected;
      final color = selected ? accent : ink;
      return MenuItemButton(
        style:
            MenuItemButton.styleFrom(
              foregroundColor: color,
              backgroundColor: selected
                  ? accent.withValues(alpha: .12)
                  : Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(7),
              ),
            ).copyWith(
              overlayColor: WidgetStateProperty.resolveWith(
                (states) => states.isEmpty ? null : ink.withValues(alpha: .09),
              ),
            ),
        leadingIcon: Icon(
          name == null ? Icons.usb_rounded : LucideIcons.nfc,
          size: 18,
          color: color,
        ),
        trailingIcon: selected
            ? Icon(Icons.check_rounded, size: 18, color: accent)
            : null,
        onPressed: () async {
          try {
            await readers.select(name);
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(s.readerFailed)));
            }
          }
        },
        child: Semantics(
          selected: selected,
          child: Text(
            name ?? s.readerAutomatic,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      minimum: EdgeInsets.all(condensed ? 8 : 14),
      child: ListenableBuilder(
        listenable: readers,
        builder: (context, _) {
          final label = readers.selected ?? s.readerAutomatic;
          final status = readers.external
              ? Hints.readerStatus(s)
              : s.readerMode;
          final tone = switch (readers.state) {
            ReaderState.connected || ReaderState.reading => accent,
            ReaderState.denied ||
            ReaderState.failed ||
            ReaderState.unsupported => error,
            _ => muted,
          };
          final icon = Icon(
            readers.external ? LucideIcons.nfc : Icons.usb_rounded,
            size: 20,
            color: tone,
          );
          return MenuAnchor(
            crossAxisUnconstrained: true,
            style: MenuStyle(
              backgroundColor: WidgetStatePropertyAll(bar.background),
              surfaceTintColor: const WidgetStatePropertyAll(
                Colors.transparent,
              ),
              elevation: const WidgetStatePropertyAll(8),
              padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
              minimumSize: const WidgetStatePropertyAll(Size(284, 0)),
              maximumSize: const WidgetStatePropertyAll(
                Size(360, double.infinity),
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: radius, side: border),
              ),
            ),
            menuChildren: [
              option(null),
              Divider(
                height: 13,
                indent: 10,
                endIndent: 10,
                color: border.color,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 3, 10, 7),
                child: Text(
                  readers.names.isEmpty ? s.readerEmpty : s.readerExternal,
                  style: TextStyle(
                    color: muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final name in readers.names) option(name),
            ],
            builder: (context, controller, _) => Tooltip(
              message: '$label · $status',
              child: Material(
                color: bar.activeItemBackground,
                shape: RoundedRectangleBorder(
                  borderRadius: radius,
                  side: border,
                ),
                child: InkWell(
                  borderRadius: radius,
                  hoverColor: ink.withValues(alpha: .07),
                  onTap: controller.isOpen ? controller.close : controller.open,
                  child: condensed
                      ? SizedBox(height: 46, child: Center(child: icon))
                      : Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              icon,
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      label.replaceFirst(
                                        RegExp(r' Reader$'),
                                        '',
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: ink,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        height: 1.3,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      status,
                                      style: TextStyle(
                                        color: tone,
                                        fontSize: 12,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.unfold_more_rounded,
                                size: 18,
                                color: muted,
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
