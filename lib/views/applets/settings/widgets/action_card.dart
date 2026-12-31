import 'package:canokey_console/controller/applets/settings/settings_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:canokey_console/helper/widgets/input_pin_dialog.dart';
import 'package:canokey_console/helper/widgets/validators.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:canokey_console/src/rust/api/protocol.dart' show CardMedium;
import 'package:canokey_console/views/applets/settings/dialogs/reset_dialog.dart';
import 'package:flutter/material.dart';

import 'info_item.dart';
import 'settings_surface.dart';

CardMedium factoryResetMedium({
  required bool mobile,
  required bool externalReader,
  required ConnectionType connectionType,
}) {
  if (externalReader ||
      connectionType == ConnectionType.nfc ||
      (mobile && connectionType == ConnectionType.none)) {
    return CardMedium.nfc;
  }
  return CardMedium.usb;
}

enum DeviceActions { all, security, recovery }

class ActionCard extends StatelessWidget {
  final SettingsController controller;

  final DeviceActions group;
  const ActionCard({
    super.key,
    required this.controller,
    this.group = DeviceActions.all,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final functions = controller.polled
        ? controller.key.getFunctionSet()
        : <Func>{};
    final serial = controller.sourceSerial;
    final resets = [
      (Func.resetWebAuthn, Applet.webauthn, s.settingsResetWebAuthn),
      (Func.resetOath, Applet.oath, s.settingsResetOATH),
      (Func.resetPass, Applet.pass, s.settingsResetPass),
      (Func.resetPiv, Applet.piv, s.settingsResetPIV),
      (Func.resetOpenPgp, Applet.openpgp, s.settingsResetOpenPGP),
      (Func.resetNdef, Applet.ndef, s.settingsResetNDEF),
    ];
    final security = <Widget>[
      if (functions.contains(Func.changeAdminPin))
        InfoItem(
          title: s.deviceAdminPin,
          onTap: () => InputPinDialog.show(
            title: s.deviceAdminPin,
            label: s.adminPin,
            confirmPin: true,
            prompt: s.changePinPrompt(6, 64),
            validators: [LengthValidator(min: 6, max: 64)],
            showSaveOption: true,
            onSubmit: (pin, savePin) async {
              await controller.changePin(pin, savePin);
            },
          ),
        ),
    ];
    final supported = resets
        .where((entry) => functions.contains(entry.$1))
        .toList();
    final single = serial == null || supported.isEmpty
        ? null
        : InfoItem(
            title: s.settingsResetSingle,
            value: s.settingsSingleImpact,
            description: true,
            onTap: () => AppDialog.show(
              AppDialogSurface(
                child: SizedBox(
                  width: AppDialogWidth.compact,
                  child: AppDialogLayout(
                    header: AppDialogHeader(title: s.settingsResetSingle),
                    body: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: SettingsRows(
                        children: [
                          for (final (_, applet, label) in supported)
                            Builder(
                              builder: (dialogContext) => InfoItem(
                                title: applet.name,
                                onTap: () {
                                  if (controller.sourceSerial != serial) {
                                    Navigator.pop(dialogContext);
                                    Prompts.showCardChanged();
                                    return;
                                  }
                                  AppDialog.replace(
                                    dialogContext,
                                    ResetDialog(
                                      applet: applet,
                                      action: label,
                                      onReset: () => controller.resetApplet(
                                        applet,
                                        expectedSerial: serial,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                    actions: [
                      AppDialogAction(
                        label: s.cancel,
                        secondary: true,
                        autofocus: true,
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
    final factory = !controller.polled || functions.contains(Func.factoryReset)
        ? InfoItem(
            title: s.settingsResetAll,
            value: s.settingsResetImpact,
            description: true,
            danger: true,
            onTap: () async {
              final medium = factoryResetMedium(
                mobile: isMobile(),
                externalReader: SmartCard.readers.external,
                connectionType: SmartCard.connectionType,
              );
              final air = medium == CardMedium.nfc;
              if (air && SmartCard.device.value?.factoryReset == false) {
                Prompts.showPrompt(s.notSupportedInNFC, PromptType.info);
                return;
              }
              final serial = controller.polled
                  ? controller.key.sn
                  : SmartCard.connectedSerial;
              final target =
                  serial ?? await controller.identifyForReset(medium);
              if (target == null || !context.mounted) return;
              ResetDialog.show(
                air: air,
                onReset: () => controller.resetCanokey(
                  confirmedMedium: medium,
                  expectedSerial: target,
                ),
              );
            },
          )
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (group != DeviceActions.recovery && security.isNotEmpty)
          AppletSectionCard(title: s.deviceSecurity, child: security.single),
        if (group != DeviceActions.security &&
            (single != null || factory != null)) ...[
          if (group == DeviceActions.all && security.isNotEmpty)
            const SizedBox(height: 32),
          AppletSectionCard(
            title: s.reset,
            child: SettingsRows(children: [?single, ?factory]),
          ),
        ],
      ],
    );
  }
}
