import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/models/piv.dart';
import 'package:flutter/material.dart';

import 'piv_surface.dart';

String pivSlotDisplayName(String title) =>
    title.replaceFirst(RegExp(r'\s*[（(][^（）()]*[）)]$'), '');

String pivSlotStatus(
  S s,
  SlotInfo? slot,
  bool hasCertificate,
  bool keyMetadataSupported,
) => slot != null
    ? (hasCertificate ? s.pivSlotKeyAndCertificate : s.pivSlotKeyOnly)
    : (hasCertificate
          ? (keyMetadataSupported
                ? s.pivSlotCertificateOnly
                : s.pivCertificatePresent)
          : (keyMetadataSupported ? s.pivEmpty : s.pivStatusUnknown));

class PivSlotListItem extends StatelessWidget {
  final String title, slotNumber;
  final SlotInfo? slot;
  final bool hasCertificate;
  final String? certificateAlgorithm;
  final bool keyMetadataSupported;
  final VoidCallback onTap;
  final VoidCallback? onSelect;
  final bool selected;
  final VoidCallback? onImport, onExport, onGenerate;
  const PivSlotListItem({
    super.key,
    required this.title,
    required this.slotNumber,
    required this.slot,
    required this.hasCertificate,
    this.certificateAlgorithm,
    this.keyMetadataSupported = true,
    required this.onTap,
    this.onSelect,
    this.selected = false,
    this.onImport,
    this.onExport,
    this.onGenerate,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final occupied = slot != null || hasCertificate;
    final algorithm = slot?.algorithmLabel ?? certificateAlgorithm;
    final status = pivSlotStatus(s, slot, hasCertificate, keyMetadataSupported);
    final c = Theme.of(context).colorScheme;
    final showMenu =
        onSelect != null || MediaQuery.sizeOf(context).width >= 768;
    final menu = PopupMenuButton<VoidCallback>(
      tooltip: s.actions,
      icon: Icon(Icons.more_horiz, size: 20, color: PivStyle.muted(context)),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        if (!selected || onImport == null)
          PopupMenuItem(value: onTap, child: Text(s.pivOpenSlot)),
        if (onImport != null)
          PopupMenuItem(value: onImport, child: Text(s.pivImportMaterial)),
        if (hasCertificate && onExport != null)
          PopupMenuItem(value: onExport, child: Text(s.pivExportCertificate)),
        if (!hasCertificate && onGenerate != null)
          PopupMenuItem(value: onGenerate, child: Text(s.pivCreateCertificate)),
      ],
    );
    return Semantics(
      selected: onSelect == null ? null : selected,
      child: Material(
        color: selected ? c.certificateSoft : Colors.transparent,
        borderRadius: ConsoleStyle.control,
        child: InkWell(
          borderRadius: ConsoleStyle.control,
          onTap: onSelect ?? onTap,
          child: Padding(
            padding: ConsoleStyle.rowInset,
            child: Row(
              children: [
                Text(
                  slotNumber,
                  style: PivStyle.monospace(context, 16).copyWith(
                    color: occupied || selected ? c.certificate : c.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pivSlotDisplayName(title),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 8,
                        runSpacing: 3,
                        children: [
                          Text(
                            status,
                            style: PivStyle.text(context, 14, secondary: true),
                          ),
                          if (algorithm != null && onSelect == null)
                            Text(
                              algorithm,
                              style: PivStyle.monospace(context, 14),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (showMenu)
                  menu
                else
                  Icon(Icons.chevron_right, size: 18, color: c.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PivSlotPolicies extends StatelessWidget {
  const PivSlotPolicies({
    super.key,
    required this.slot,
    this.supportsTouch = true,
  });
  final SlotInfo slot;
  final bool supportsTouch;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Wrap(
      spacing: 20,
      runSpacing: 8,
      children: [
        for (final pair in [
          (s.pivAlgorithm, slot.algorithmLabel),
          (s.pivPinPolicy, pinPolicyLabel(context, slot.pinPolicy)),
          if (supportsTouch)
            (s.pivTouchPolicy, touchPolicyLabel(context, slot.touchPolicy)),
        ])
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(pair.$1, style: PivStyle.text(context, 13, secondary: true)),
              Text(pair.$2, style: PivStyle.text(context, 13, bold: true)),
            ],
          ),
      ],
    );
  }

  static String pinPolicyLabel(BuildContext context, PinPolicy policy) {
    final value = switch (policy) {
      PinPolicy.defaultPolicy => S.of(context).pivPinPolicyDefault,
      PinPolicy.never => S.of(context).pivPinPolicyNever,
      PinPolicy.once => S.of(context).pivPinPolicyOnce,
      PinPolicy.always => S.of(context).pivPinPolicyAlways,
    };
    return value;
  }

  static String touchPolicyLabel(BuildContext context, TouchPolicy policy) {
    final value = switch (policy) {
      TouchPolicy.defaultPolicy => S.of(context).pivTouchPolicyDefault,
      TouchPolicy.never => S.of(context).pivTouchPolicyNever,
      TouchPolicy.always => S.of(context).pivTouchPolicyAlways,
      TouchPolicy.cached => S.of(context).pivTouchPolicyCached,
    };
    return value;
  }
}
