import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/localization/hints.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/src/rust/api/protocol.dart' show ProductKind;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

// Discovery may outlive an NFC scan. Only show a model on a current USB connection.
String? get connectedUsbModel {
  if (SmartCard.connectedSerial == null ||
      SmartCard.usesNfc ||
      (SmartCard.connectionType != ConnectionType.ccid &&
          SmartCard.connectionType != ConnectionType.webusb)) {
    return null;
  }
  return switch (SmartCard.device.value?.kind) {
    ProductKind.nano => 'CanoKey Nano',
    ProductKind.canary => 'CanoKey Canary',
    _ => null,
  };
}

class ReaderSelector extends StatelessWidget {
  const ReaderSelector({super.key, required this.condensed});

  final bool condensed;

  @override
  Widget build(BuildContext context) {
    final readers = SmartCard.readers;
    final s = S.of(context);
    final colors = Theme.of(context).colorScheme;
    final ink = colors.onSurface;
    final muted = colors.onSurfaceVariant;
    final accent = colors.link;
    final text = Theme.of(context).textTheme;
    final error = colors.error;
    const radius = ConsoleStyle.control;
    final border = BorderSide(color: colors.outlineVariant);

    Widget option(String? name) {
      final selected = name == readers.selected;
      final color = selected ? accent : ink;
      return MenuItemButton(
        style:
            MenuItemButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: color,
              backgroundColor: selected
                  ? colors.primaryContainer
                  : Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: ConsoleStyle.control),
            ).copyWith(
              overlayColor: WidgetStateProperty.resolveWith(
                (states) => states.isEmpty ? null : ink.withValues(alpha: .09),
              ),
            ),
        leadingIcon: Icon(
          name == null ? Icons.sync_rounded : LucideIcons.nfc,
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
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(s.readerFailed)));
            }
          }
        },
        child: Semantics(
          selected: selected,
          child: Text(
            name ?? s.readerAutomatic,
            style: text.bodyMedium!.copyWith(
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      minimum: EdgeInsets.all(condensed ? 8 : 14),
      child: ListenableBuilder(
        listenable: Listenable.merge([readers, SmartCard.device]),
        builder: (context, _) {
          final model = connectedUsbModel;
          final label = model ?? readers.selected ?? s.readerAutomatic;
          final status = readers.external
              ? Hints.readerStatus(s)
              : model == null
              ? s.readerMode
              : 'USB · ${s.readerAutomatic}';
          final tone = switch (readers.state) {
            ReaderState.connected || ReaderState.reading => accent,
            ReaderState.denied ||
            ReaderState.failed ||
            ReaderState.unsupported => error,
            _ => muted,
          };
          final icon = Icon(
            readers.external
                ? LucideIcons.nfc
                : model == null
                ? Icons.sync_rounded
                : LucideIcons.usb,
            size: 20,
            color: tone,
          );
          return MenuAnchor(
            crossAxisUnconstrained: true,
            style: MenuStyle(
              backgroundColor: WidgetStatePropertyAll(colors.surface),
              surfaceTintColor: const WidgetStatePropertyAll(
                Colors.transparent,
              ),
              elevation: const WidgetStatePropertyAll(3),
              padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
              minimumSize: const WidgetStatePropertyAll(Size(284, 0)),
              maximumSize: const WidgetStatePropertyAll(
                Size(360, double.infinity),
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: ConsoleStyle.card),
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
                  style: text.bodySmall!.copyWith(
                    color: muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final name in readers.names) option(name),
            ],
            builder: (context, controller, _) => Tooltip(
              message: '$label · $status',
              child: Material(
                color: Colors.transparent,
                borderRadius: radius,
                child: InkWell(
                  borderRadius: radius,
                  hoverColor: ink.withValues(alpha: .04),
                  onTap: controller.isOpen ? controller.close : controller.open,
                  child: condensed
                      ? SizedBox(height: 48, child: Center(child: icon))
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
                                      style: text.labelLarge,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      status,
                                      style: text.bodySmall!.copyWith(
                                        color: tone,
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
