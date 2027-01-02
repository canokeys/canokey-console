import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:canokey_console/helper/widgets/pin_management.dart';
import 'package:canokey_console/models/piv.dart';
import 'package:flutter/material.dart';

import 'piv_slot_manager.dart';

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
    final pins = [
      PinManagementRow(
        title: 'PIN',
        detail: PinAttempts(
          pinInfo?.remainingCount ?? pinRetriesRemaining,
          total: pinInfo?.retriesCount,
          showTotal: true,
        ),
        action: s.changePin,
        onPressed: onChangePin,
        blocked: pinBlocked,
      ),
      PinManagementRow(
        title: 'PUK',
        detail: PinAttempts(
          pukInfo?.remainingCount,
          total: pukInfo?.retriesCount,
          showTotal: true,
        ),
        action: pinOnlyMode ? null : s.pivChangePUK,
        onPressed: pinOnlyMode ? null : onChangePuk,
        blocked: pukBlocked,
      ),
    ];
    final management = [
      PinManagementRow(
        title: s.pivManagementKey,
        detail: Text(
          [
            managementKeyAlgorithm.label,
            if (supportsTouch) _touchPolicyLabel(context),
          ].join(' · '),
          style: t.textTheme.bodySmall,
        ),
        action: s.pivChangeManagementKey,
        onPressed: onChangeManagementKey,
      ),
      if (supportsPinOnlyMode)
        PinManagementRow(
          title: s.pivManagementKeyAuthentication,
          detail: Text(
            pinOnlyMode ? s.pivPinProtectedKeyOnCard : s.pivManualManagementKey,
            style: t.textTheme.bodySmall,
          ),
          action: s.change,
          onPressed: onTogglePinOnlyMode,
        ),
    ];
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
                  child: PinManagementList(pins),
                ),
                Expanded(child: PinManagementList(management)),
              ],
            );
          }
          return PinManagementList([...pins, ...management]);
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
