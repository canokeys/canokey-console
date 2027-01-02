import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:canokey_console/models/openpgp.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class OpenPgpKeySlotsCard extends StatelessWidget {
  final OpenPgpCardInfo info;

  final bool supportsTouch;
  const OpenPgpKeySlotsCard({
    super.key,
    required this.info,
    this.supportsTouch = true,
  });

  @override
  Widget build(BuildContext context) {
    return AppletSectionCard(
      title: S.of(context).openpgpKeys,
      child: Column(
        children: [
          for (final type in OpenPgpKeyType.values) ...[
            if (type != OpenPgpKeyType.values.first)
              const Divider(height: 6, indent: 43, endIndent: 12),
            _slot(context, info.keySlots[type]!),
          ],
        ],
      ),
    );
  }

  Widget _slot(BuildContext context, OpenPgpKeySlotInfo slot) {
    final t = Theme.of(context);
    final s = S.of(context);
    final icon = switch (slot.type) {
      OpenPgpKeyType.signature => LucideIcons.pencil,
      OpenPgpKeyType.encryption => LucideIcons.fileLock,
      OpenPgpKeyType.authentication => LucideIcons.shieldCheck,
    };
    return Padding(
      padding: ConsoleStyle.rowInset,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: t.colorScheme.key, size: 19),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  children: [
                    Text(slot.type.label, style: t.textTheme.titleSmall),
                    Text(
                      [
                        slot.hasKey ? s.openpgpKeyImported : s.openpgpKeyEmpty,
                        if (supportsTouch)
                          _touchPolicyLabel(context, slot.touchPolicy),
                      ].join(' · '),
                      style: t.textTheme.bodySmall,
                    ),
                  ],
                ),
                if (slot.fingerprint case final fingerprint?) ...[
                  const SizedBox(height: 6),
                  SelectableText(
                    fingerprint,
                    style: t.textTheme.bodySmall!.copyWith(
                      fontFamily: ConsoleStyle.mono,
                      fontSize: 14,
                      color: t.colorScheme.onSurface,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _touchPolicyLabel(BuildContext context, OpenPgpTouchPolicy policy) {
    switch (policy) {
      case OpenPgpTouchPolicy.off:
        return S.of(context).openpgpTouchOffLabel;
      case OpenPgpTouchPolicy.on:
        return S.of(context).openpgpTouchOnLabel;
      case OpenPgpTouchPolicy.permanent:
        return S.of(context).openpgpTouchPermanentLabel;
      case OpenPgpTouchPolicy.cached:
        return S.of(context).openpgpTouchCachedLabel;
      case OpenPgpTouchPolicy.cachedPermanent:
        return S.of(context).openpgpTouchPermanentCachedLabel;
    }
  }
}
