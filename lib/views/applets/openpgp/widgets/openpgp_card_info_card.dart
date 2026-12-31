import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:canokey_console/models/openpgp.dart';
import 'package:canokey_console/views/applets/settings/widgets/info_item.dart';
import 'package:canokey_console/views/applets/settings/widgets/settings_surface.dart';
import 'package:flutter/material.dart';

class OpenPgpCardInfoCard extends StatelessWidget {
  final OpenPgpCardInfo info;
  const OpenPgpCardInfoCard({super.key, required this.info});

  @override
  Widget build(BuildContext context) {
    return AppletSectionCard(
      title: S.of(context).openpgpCardInfo,
      child: SettingsRows(
        children: [
          if (info.version.isNotEmpty)
            InfoItem(title: S.of(context).openpgpVersion, value: info.version),
          if (info.manufacturer.isNotEmpty)
            InfoItem(
              title: S.of(context).openpgpManufacturer,
              value: info.manufacturer,
            ),
          if (info.serialNumber.isNotEmpty)
            InfoItem(
              monospace: true,
              title: S.of(context).openpgpSN,
              value: info.serialNumber,
            ),
          if (info.cardHolder.isNotEmpty)
            InfoItem(
              title: S.of(context).openpgpCardHolder,
              value: info.cardHolder,
            ),
          if (info.publicKeyUrl.isNotEmpty)
            InfoItem(
              title: S.of(context).openpgpPubkeyUrl,
              value: info.publicKeyUrl,
            ),
        ],
      ),
    );
  }
}
