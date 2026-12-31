import 'package:canokey_console/controller/applets/pass/pass_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/models/pass.dart';
import 'package:canokey_console/views/applets/pass/dialogs/slot_config_dialog.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SlotCard extends StatelessWidget {
  final String title;
  final PassSlot slot;
  final int slotIndex;
  final PassController controller;

  const SlotCard({
    super.key,
    required this.title,
    required this.slot,
    required this.slotIndex,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = S.of(context);
    final c = t.colorScheme;
    final configured =
        slot.type != PassSlotType.none && slot.type != PassSlotType.unknown;
    return Material(
      color: c.surface,
      borderRadius: ConsoleStyle.card,
      child: InkWell(
        borderRadius: ConsoleStyle.card,
        onTap: () => SlotConfigDialog.show(
          index: slotIndex,
          slot: slot,
          hmacSha1Supported: controller.hmacSha1Supported,
          onSetSlot: controller.setSlot,
        ),
        child: Padding(
          padding: ConsoleStyle.inset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    slotIndex == PassController.short
                        ? LucideIcons.hand
                        : LucideIcons.clock,
                    color: c.touch,
                    size: 21,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(title, style: t.textTheme.titleMedium)),
                  Tooltip(
                    message: s.slotTitle(title),
                    child: Icon(
                      slot.type == PassSlotType.none
                          ? LucideIcons.plus
                          : LucideIcons.pencil,
                      size: 18,
                      color: c.link,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(s.passStatus, style: t.textTheme.bodySmall),
                  if (configured)
                    Text(
                      s.passConfigured,
                      style: t.textTheme.bodyMedium!.copyWith(color: c.link),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                configured
                    ? _slotStatus(context)
                    : slot.type == PassSlotType.unknown
                    ? s.passSlotUnknown
                    : s.passUnconfigured,
                style: configured
                    ? t.textTheme.titleLarge
                    : t.textTheme.bodyLarge,
              ),
              if (configured && slot.withEnter) ...[
                const SizedBox(height: 6),
                Text(s.passSlotWithEnter, style: t.textTheme.bodySmall),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _slotStatus(BuildContext context) => switch (slot.type) {
    PassSlotType.none => S.of(context).passSlotOff,
    PassSlotType.oath => '${S.of(context).passSlotHotp} (${slot.name})',
    PassSlotType.static => S.of(context).passSlotStatic,
    PassSlotType.hmacSha1 => S.of(context).passSlotHmacSha1,
    PassSlotType.unknown => S.of(context).passSlotUnknown,
  };
}
