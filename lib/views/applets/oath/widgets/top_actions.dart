import 'package:canokey_console/controller/applets/oath/oath_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/helper/widgets/input_pin_dialog.dart';
import 'package:canokey_console/models/oath.dart';
import 'package:canokey_console/views/layout/layout.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TopActions extends StatelessWidget {
  final OathController controller;

  final VoidCallback onQrScan;
  final VoidCallback onScreenCapture;
  final VoidCallback onManualAdd;

  const TopActions({
    super.key,
    required this.controller,
    required this.onQrScan,
    required this.onScreenCapture,
    required this.onManualAdd,
  });

  @override
  Widget build(BuildContext context) {
    if (!controller.polled) return const SizedBox.shrink();
    final s = S.of(context);
    final c = Theme.of(context).colorScheme;
    final narrow =
        ConsoleWidth.of(context) == ConsoleWidth.phone ||
        MediaQuery.textScalerOf(context).scale(14) > 17;
    void setCode() {
      InputPinDialog.show(
        title: S.of(context).oathSetCode,
        label: S.of(context).oathCode,
        prompt: S.of(context).oathNewCodePrompt,
        required: false,
        showSaveOption: true,
        onSubmit: (code, saveCode) async {
          await controller.setCode(code, saveCode);
        },
      );
    }

    final canSet = controller.version != OathVersion.legacy;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (canSet && !narrow) ...[
          OutlinedButton.icon(
            onPressed: setCode,
            icon: const Icon(LucideIcons.lock, size: 16),
            label: Text(s.oathSetCode),
          ),
          const SizedBox(width: 8),
        ],
        PopupMenuButton<void>(
          tooltip: s.oathAddAccount,
          position: PopupMenuPosition.under,
          icon: narrow ? Icon(LucideIcons.plus, color: c.onPrimary) : null,
          style: narrow
              ? IconButton.styleFrom(backgroundColor: c.primary)
              : null,
          child: narrow
              ? null
              : Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Ink(
                    decoration: BoxDecoration(
                      color: c.primary,
                      borderRadius: ConsoleStyle.control,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.plus, size: 18, color: c.onPrimary),
                        const SizedBox(width: 8),
                        Text(
                          s.oathAddAccount,
                          style: Theme.of(context).textTheme.labelLarge!
                              .copyWith(color: c.onPrimary),
                        ),
                      ],
                    ),
                  ),
                ),
          itemBuilder: (_) => [
            if (!isDesktop())
              PopupMenuItem(onTap: onQrScan, child: Text(s.oathAddByScanning)),
            if (isWeb() || isDesktop())
              PopupMenuItem(
                onTap: onScreenCapture,
                child: Text(s.oathAddByScreen),
              ),
            PopupMenuItem(onTap: onManualAdd, child: Text(s.oathAddManually)),
          ],
        ),

        if (narrow && (canSet || isWeb() || isIOSApp()))
          PopupMenuButton<void>(
            tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
            icon: const Icon(LucideIcons.moreHorizontal),
            itemBuilder: (_) => [
              if (canSet)
                PopupMenuItem(onTap: setCode, child: Text(s.oathSetCode)),
              if (isWeb() || isIOSApp())
                PopupMenuItem(
                  onTap: controller.refreshData,
                  child: Text(s.refresh),
                ),
            ],
          ),
      ],
    );
  }
}
