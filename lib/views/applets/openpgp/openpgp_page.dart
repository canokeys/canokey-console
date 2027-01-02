import 'package:canokey_console/controller/applets/openpgp/openpgp_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/helper/widgets/applet_disabled_screen.dart';
import 'package:canokey_console/helper/widgets/change_pin_dialog.dart';
import 'package:canokey_console/helper/widgets/poll_canokey_screen.dart';
import 'package:canokey_console/helper/widgets/validators.dart';
import 'package:canokey_console/views/applets/openpgp/dialogs/openpgp_pin_retries_dialog.dart';
import 'package:canokey_console/views/applets/openpgp/dialogs/openpgp_reset_code_dialog.dart';
import 'package:canokey_console/views/applets/openpgp/dialogs/openpgp_signature_pin_policy_dialog.dart';
import 'package:canokey_console/views/applets/openpgp/dialogs/openpgp_touch_cache_time_dialog.dart';
import 'package:canokey_console/views/applets/openpgp/dialogs/openpgp_touch_policy_dialog.dart';
import 'package:canokey_console/views/applets/openpgp/dialogs/openpgp_unblock_pin_dialog.dart';
import 'package:canokey_console/views/applets/openpgp/widgets/openpgp_card_info_card.dart';
import 'package:canokey_console/views/applets/openpgp/widgets/openpgp_key_slots_card.dart';
import 'package:canokey_console/views/applets/openpgp/widgets/openpgp_pin_management_card.dart';
import 'package:canokey_console/views/applets/openpgp/widgets/openpgp_touch_policy_card.dart';
import 'package:canokey_console/views/layout/layout.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class OpenPgpPage extends StatefulWidget {
  const OpenPgpPage({super.key});

  @override
  State<OpenPgpPage> createState() => _OpenPgpPageState();
}

class _OpenPgpPageState extends State<OpenPgpPage> {
  final OpenPgpController controller = Get.put(OpenPgpController());

  @override
  Widget build(BuildContext context) =>
      GetBuilder(init: controller, builder: (_) => _buildLayout(context));

  Widget _buildLayout(BuildContext context) {
    final available = controller.polled && controller.disabledMessage == null;
    final cardWidth = MediaQuery.textScalerOf(context).scale(14) > 17
        ? PageWidth.standard
        : PageWidth.workspace;
    return Layout(
      pageWidth: available && controller.cardInfo != null
          ? cardWidth
          : PageWidth.status,
      title: 'OpenPGP',
      onRefresh: controller.refreshData,
      topActions: available && (isWeb() || isIOSApp())
          ? IconButton(
              tooltip: S.of(context).refresh,
              icon: Icon(
                LucideIcons.refreshCw,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              onPressed: controller.refreshData,
            )
          : const SizedBox.shrink(),
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (controller.disabledMessage != null) {
      return AppletDisabledScreen(
        message: controller.disabledMessage!,
        onRead: controller.refreshData,
      );
    }
    final info = controller.cardInfo;
    if (!controller.polled || info == null) {
      return PollCanoKeyScreen(
        previouslyRead: controller.sourceSerial != null,
        onRead: controller.refreshData,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final pinCard = OpenPgpPinManagementCard(
          pinState: info.pinState,
          supportsPinRetryConfig: controller.supportsPinRetryConfig,
          onChangeUserPin: _showChangeUserPin,
          onChangeAdminPin: _showChangeAdminPin,
          onUnblockPin: () => OpenPgpUnblockPinDialog.show(
            adminAvailable: info.pinState.adminRetries != 0,
            resetAvailable: info.pinState.resetRetries != 0,
            onSubmitWithAdmin: controller.unblockUserPinWithAdmin,
            onSubmitWithResetCode: controller.unblockUserPinWithResetCode,
          ),
          onSetResetCode: () =>
              OpenPgpResetCodeDialog.show(onSubmit: controller.setResetCode),
          onSetPinRetries: () =>
              OpenPgpPinRetriesDialog.show(onSubmit: controller.setPinRetries),
          onSetSignaturePinPolicy: () => OpenPgpSignaturePinPolicyDialog.show(
            pinState: info.pinState,
            onSubmit: controller.setSignaturePinPolicy,
          ),
        );
        final fields = [
          info.version,
          info.manufacturer,
          info.serialNumber,
          info.cardHolder,
          info.publicKeyUrl,
        ].where((field) => field.isNotEmpty);
        final identity = [
          if (fields.isNotEmpty) OpenPgpCardInfoCard(info: info),
          OpenPgpKeySlotsCard(
            info: info,
            supportsTouch: controller.supportsTouch,
          ),
        ];
        final policies = [
          pinCard,
          if (controller.supportsTouch)
            OpenPgpTouchPolicyCard(
              info: info,
              onChange: (slot) => OpenPgpTouchPolicyDialog.show(
                slot: slot,
                onSubmit: controller.setTouchPolicy,
              ),
              onChangeCacheTime: () => OpenPgpTouchCacheTimeDialog.show(
                currentSeconds: info.touchCacheTime,
                onSubmit: controller.setTouchCacheTime,
              ),
            ),
        ];
        Widget groups(List<Widget> children) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: ConsoleStyle.section,
          children: children,
        );
        if (constraints.maxWidth < 856 ||
            MediaQuery.textScalerOf(context).scale(14) > 17) {
          return groups(
            info.pinState.userRetries == 0
                ? [pinCard, ...identity, ...policies.skip(1)]
                : [...identity, ...policies],
          );
        }
        Widget pair(Widget left, Widget right) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: ConsoleStyle.gutter,
          children: [
            Expanded(child: left),
            SizedBox(
              width: (constraints.maxWidth * .49).clamp(425.0, 570.0),
              child: right,
            ),
          ],
        );
        // Full card metadata and PIN controls are comparable in height.
        // Sparse and legacy cards can flow independently in each column.
        if (identity.length == 2 &&
            policies.length == 2 &&
            fields.length >= 4) {
          return groups([
            pair(identity.first, pinCard),
            pair(identity.last, policies.last),
          ]);
        }
        return pair(groups(identity), groups(policies));
      },
    );
  }

  void _showChangeUserPin() {
    ChangePinDialog.show(
      title: S.of(context).changePin,
      oldValueLabel: S.of(context).oldPin,
      newValueLabel: S.of(context).newPin,
      prompt: S.of(context).openpgpUserPinLength,
      validators: [LengthValidator(min: 6, max: 64)],
      onSubmit: controller.changeUserPin,
    );
  }

  void _showChangeAdminPin() {
    ChangePinDialog.show(
      title: S.of(context).openpgpChangeAdminPin,
      oldValueLabel: S.of(context).openpgpCurrentAdminPin,
      newValueLabel: S.of(context).openpgpNewAdminPin,
      prompt: S.of(context).openpgpAdminPinLength,
      validators: [LengthValidator(min: 8, max: 64)],
      onSubmit: controller.changeAdminPin,
    );
  }
}
