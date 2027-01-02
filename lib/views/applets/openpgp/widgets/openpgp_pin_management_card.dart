import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:canokey_console/helper/widgets/pin_management.dart';
import 'package:canokey_console/models/openpgp.dart';
import 'package:flutter/material.dart';

class OpenPgpPinManagementCard extends StatelessWidget {
  final OpenPgpPinState pinState;
  final VoidCallback onChangeUserPin;
  final VoidCallback onChangeAdminPin;
  final VoidCallback onUnblockPin;
  final VoidCallback onSetResetCode;
  final VoidCallback onSetPinRetries;
  final VoidCallback onSetSignaturePinPolicy;
  final bool supportsPinRetryConfig;

  const OpenPgpPinManagementCard({
    super.key,
    required this.pinState,
    required this.onChangeUserPin,
    required this.onChangeAdminPin,
    required this.onUnblockPin,
    required this.onSetResetCode,
    required this.onSetPinRetries,
    required this.onSetSignaturePinPolicy,
    required this.supportsPinRetryConfig,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final adminEnabled = pinState.adminRetries != 0;
    final locked = pinState.userRetries == 0;
    final recoverable = adminEnabled || pinState.resetRetries != 0;
    return AppletSectionCard(
      title: s.pivPinManagement,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (locked && !recoverable) Text(s.pgpNoRecovery),
          PinManagementList([
            PinManagementRow(
              title: locked && recoverable ? s.pgpUserLocked : s.openpgpUserPin,
              detail: PinAttempts(pinState.userRetries),
              action: locked ? s.openpgpUnblockUserPin : s.changePin,
              onPressed: locked ? onUnblockPin : onChangeUserPin,
              blocked: locked && !recoverable,
            ),
            PinManagementRow(
              title: s.openpgpAdminPin,
              detail: PinAttempts(pinState.adminRetries),
              action: s.openpgpChangeAdminPin,
              onPressed: onChangeAdminPin,
              blocked: !adminEnabled,
            ),
            PinManagementRow(
              title: s.openpgpResetCode,
              detail: PinAttempts(pinState.resetRetries),
              action: s.openpgpSetResetCode,
              onPressed: adminEnabled ? onSetResetCode : null,
            ),
            PinManagementRow(
              title: s.openpgpSignaturePin,
              detail: Text(
                pinState.signaturePinForced
                    ? s.openpgpVerifyEverySignature
                    : s.openpgpVerifyOnceAfterInsertion,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              action: s.openpgpSignaturePinPolicy,
              onPressed: adminEnabled ? onSetSignaturePinPolicy : null,
            ),
            if (supportsPinRetryConfig)
              PinManagementRow(
                title: s.pivPinRetries,
                action: s.change,
                onPressed: adminEnabled ? onSetPinRetries : null,
              ),
          ]),
        ],
      ),
    );
  }
}
