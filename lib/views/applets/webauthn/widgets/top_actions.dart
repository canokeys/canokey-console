import 'package:canokey_console/controller/applets/webauthn/webauthn_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/helper/widgets/input_pin_dialog.dart';
import 'package:canokey_console/helper/widgets/validators.dart';
import 'package:canokey_console/views/applets/webauthn/dialogs/authenticator_config_dialog.dart';
import 'package:canokey_console/views/layout/layout.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TopActions extends StatelessWidget {
  final WebAuthnController controller;

  const TopActions({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    if (!controller.polled || controller.disabledMessage != null) {
      return const SizedBox.shrink();
    }
    final s = S.of(context);
    void changePin() {
      InputPinDialog.show(
        title: S.of(context).changePin,
        label: 'PIN',
        prompt: S
            .of(context)
            .webauthnSetPinPrompt(controller.minPinLength ?? 4),
        confirmPin: true,
        validators: [
          WebAuthnPinValidator(minLength: controller.minPinLength ?? 4),
        ],
        showSaveOption: true,
        onSubmit: (pin, savePin) async {
          await controller.changePin(pin, savePin);
        },
      );
    }

    Future<void> configure() async {
      await AuthenticatorConfigDialog.show(
        alwaysUv: controller.alwaysUv,
        minPinLength: controller.minPinLength,
        onToggleAlwaysUv: controller.toggleAlwaysUv,
        onSetMinPinLength: controller.setMinPinLength,
        onEnableLongTouch: controller.enableLongTouchForReset,
      );
    }

    final compact =
        ConsoleWidth.of(context) == ConsoleWidth.phone ||
        MediaQuery.textScalerOf(context).scale(14) > 17;
    if (compact) {
      return PopupMenuButton<void>(
        tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
        icon: const Icon(LucideIcons.moreHorizontal),
        itemBuilder: (_) => [
          PopupMenuItem(onTap: changePin, child: Text(s.changePin)),
          if (controller.supportsConfig)
            PopupMenuItem(
              onTap: configure,
              child: Text(s.webauthnAuthenticatorSettings),
            ),
          if (isWeb() || isIOSApp())
            PopupMenuItem(
              onTap: controller.refreshData,
              child: Text(s.refresh),
            ),
        ],
      );
    }
    if (ConsoleWidth.of(context) == ConsoleWidth.tablet) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: changePin,
            tooltip: s.changePin,
            icon: const Icon(LucideIcons.lock),
          ),
          if (controller.supportsConfig)
            IconButton(
              onPressed: configure,
              tooltip: s.webauthnAuthenticatorSettings,
              icon: const Icon(LucideIcons.settings2),
            ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton.icon(
          onPressed: changePin,
          icon: const Icon(LucideIcons.lock, size: 16),
          label: Text(s.changePin),
        ),
        if (controller.supportsConfig) ...[
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: configure,
            icon: const Icon(LucideIcons.settings2, size: 16),
            label: Text(s.webauthnAuthenticatorSettings),
          ),
        ],
      ],
    );
  }
}
