import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:canokey_console/models/piv.dart';
import 'package:flutter/material.dart';

import 'piv_slot_manager.dart';
import 'piv_surface.dart';

class PivPinManagementCard extends StatelessWidget {
  final SlotInfo? pinInfo;
  final int? pinRetriesRemaining;
  final SlotInfo? pukInfo;
  final AlgorithmType managementKeyAlgorithm;
  final TouchPolicy managementKeyTouchPolicy;
  final bool supportsTouch;
  final bool pinOnlyMode;
  final bool supportsPinOnlyMode;
  final VoidCallback onChangePin;
  final VoidCallback onChangePuk;
  final VoidCallback onChangeManagementKey;
  final VoidCallback onTogglePinOnlyMode;

  const PivPinManagementCard({
    super.key,
    required this.pinInfo,
    this.pinRetriesRemaining,
    required this.pukInfo,
    required this.managementKeyAlgorithm,
    required this.managementKeyTouchPolicy,
    this.supportsTouch = true,
    required this.pinOnlyMode,
    required this.supportsPinOnlyMode,
    required this.onChangePin,
    required this.onChangePuk,
    required this.onChangeManagementKey,
    required this.onTogglePinOnlyMode,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final pinBlocked = (pinInfo?.remainingCount ?? pinRetriesRemaining) == 0;
    final pukBlocked = pukInfo?.remainingCount == 0;

    final t = Theme.of(context);
    Widget attempts(SlotInfo? info, int? count) {
      final remaining = info?.remainingCount ?? count;
      final style = t.textTheme.bodySmall!.copyWith(
        color: remaining == 0
            ? t.colorScheme.error
            : remaining == 1
            ? t.colorScheme.attention
            : t.colorScheme.onSurfaceVariant,
      );
      return Wrap(
        spacing: 6,
        runSpacing: 3,
        children: [
          Text(s.pivRetriesRemaining, style: t.textTheme.bodySmall),
          Text(
            '${remaining ?? '—'} / ${info?.retriesCount ?? '—'}',
            style: style,
          ),
        ],
      );
    }

    Widget setting(
      String title,
      Widget? detail,
      String action,
      VoidCallback? onPressed, {
      bool blocked = false,
    }) {
      final info = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 3,
        children: [
          Text(title, style: t.textTheme.bodyLarge),
          ?detail,
        ],
      );
      final control = blocked
          ? Text(
              s.pivStatusBlocked,
              style: t.textTheme.labelLarge!.copyWith(
                color: t.colorScheme.error,
              ),
            )
          : onPressed == null
          ? null
          : PivButton(
              label: action,
              onPressed: onPressed,
              width: null,
              compact: true,
              plain: true,
            );
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: LayoutBuilder(
          builder: (context, box) {
            if (control == null) return info;
            if (box.maxWidth <
                276 * MediaQuery.textScalerOf(context).scale(14) / 14) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  info,
                  Align(alignment: Alignment.centerLeft, child: control),
                ],
              );
            }
            return Row(
              spacing: 8,
              children: [
                SizedBox(
                  width: (box.maxWidth * .5).clamp(134.0, 212.0),
                  child: info,
                ),
                Flexible(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 240),
                      child: control,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
    }

    final pins = [
      setting(
        'PIN',
        attempts(pinInfo, pinRetriesRemaining),
        s.changePin,
        onChangePin,
        blocked: pinBlocked,
      ),
      setting(
        'PUK',
        attempts(pukInfo, null),
        s.pivChangePUK,
        pinOnlyMode ? null : onChangePuk,
        blocked: pukBlocked,
      ),
    ];
    final management = [
      setting(
        s.pivManagementKey,
        Text(
          [
            managementKeyAlgorithm.label,
            if (supportsTouch) _touchPolicyLabel(context),
          ].join(' · '),
          style: t.textTheme.bodySmall,
        ),
        s.pivChangeManagementKey,
        onChangeManagementKey,
      ),
      if (supportsPinOnlyMode)
        setting(
          s.pivManagementKeyAuthentication,
          Text(
            pinOnlyMode ? s.pivPinProtectedKeyOnCard : s.pivManualManagementKey,
            style: t.textTheme.bodySmall,
          ),
          s.change,
          onTogglePinOnlyMode,
        ),
    ];
    Widget entries(List<Widget> widgets) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, w) in widgets.indexed) ...[
          if (i > 0) const Divider(height: 6),
          w,
        ],
      ],
    );
    return AppletSectionCard(
      title: s.pivAdmin,
      child: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth >= 880 &&
              MediaQuery.textScalerOf(context).scale(14) <= 18) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: slotGutter,
              children: [
                SizedBox(
                  width: slotColumnWidth(box.maxWidth),
                  child: entries(pins),
                ),
                Expanded(child: entries(management)),
              ],
            );
          }
          return entries([...pins, ...management]);
        },
      ),
    );
  }

  String _touchPolicyLabel(BuildContext context) {
    final value = switch (managementKeyTouchPolicy) {
      TouchPolicy.defaultPolicy => S.of(context).pivTouchPolicyDefault,
      TouchPolicy.never => S.of(context).pivTouchPolicyNever,
      TouchPolicy.always => S.of(context).pivTouchPolicyAlways,
      TouchPolicy.cached => S.of(context).pivTouchPolicyCached,
    };
    return '${S.of(context).pivTouchPolicy}: $value';
  }
}
