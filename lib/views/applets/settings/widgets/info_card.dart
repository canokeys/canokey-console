import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/serial_number.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:canokey_console/src/rust/api/protocol.dart' show ProductKind;
import 'package:canokey_console/views/applets/settings/dialogs/storage_usage_dialog.dart';
import 'package:canokey_console/views/applets/settings/widgets/info_item.dart';
import 'package:canokey_console/views/applets/settings/widgets/settings_surface.dart';
import 'package:flutter/material.dart';

class InfoCard extends StatelessWidget {
  final CanoKey canokey;
  const InfoCard({super.key, required this.canokey});

  @override
  Widget build(BuildContext context) {
    final storage = canokey.storageUsage;
    final ratio = storage == null || storage.totalKiB <= 0
        ? null
        : (storage.usedKiB / storage.totalKiB).clamp(0.0, 1.0);
    final t = Theme.of(context);
    return AppletPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              canokey.model.isEmpty
                  ? S.of(context).deviceUnknownModel
                  : canokey.model,
              style: t.textTheme.headlineSmall,
            ),
          ),
          if (canokey.features?.kind == ProductKind.dev)
            Text(
              S.of(context).deviceDevelopmentOnly,
              style: t.textTheme.bodyMedium!.copyWith(
                color: t.colorScheme.attention,
              ),
            ),
          const SizedBox(height: 12),
          SettingsRows(
            children: [
              InfoItem(
                title: S.of(context).settingsFirmwareVersion,
                value: canokey.firmwareVersion,
              ),
              InfoItem(
                monospace: true,
                title: S.of(context).settingsSN,
                value: serialNumberToDecimal(canokey.sn),
              ),
              if (storage != null)
                InfoItem(
                  title: S.of(context).settingsStorageUsage,
                  value:
                      '${storage.usedKiB} / ${storage.totalKiB} KiB${ratio == null ? '' : ' (${(ratio * 100).round()}%)'}',
                  onTap: () => StorageUsageDialog.show(storage),
                ),
            ],
          ),
          if (ratio != null) ...[
            LinearProgressIndicator(
              value: ratio,
              minHeight: 5,
              borderRadius: ConsoleStyle.control,
              backgroundColor: t.colorScheme.edge,
              semanticsLabel: S.of(context).settingsStorageUsage,
            ),
            const SizedBox(height: 12),
          ],
          ExpansionTile(
            shape: const RoundedRectangleBorder(
              borderRadius: ConsoleStyle.control,
            ),
            collapsedShape: const RoundedRectangleBorder(
              borderRadius: ConsoleStyle.control,
            ),
            iconColor: t.colorScheme.link,
            tilePadding: const EdgeInsets.symmetric(horizontal: 12),
            title: Text(
              S.of(context).deviceDetails,
              style: t.textTheme.bodyLarge,
            ),
            children: [
              if (canokey.coreCommit != null)
                InfoItem(
                  monospace: true,
                  title: S.of(context).settingsCoreCommit,
                  value: canokey.coreCommit!,
                ),
              InfoItem(
                monospace: true,
                title: S.of(context).settingsChipId,
                value: canokey.chipId,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
