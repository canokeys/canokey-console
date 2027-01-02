import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/localization/hints.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/helper/utils/apple_device.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ReadDeviceButton extends StatelessWidget {
  const ReadDeviceButton({super.key, required this.icon, required this.onRead})
    : _refresh = false;

  const ReadDeviceButton.refresh({super.key, required this.onRead})
    : icon = LucideIcons.refreshCw,
      _refresh = true;

  final IconData icon;
  final VoidCallback onRead;
  final bool _refresh;

  @override
  Widget build(BuildContext context) {
    final iPhone = isIOSApp() && !AppleDevice.isIPad;
    final style = iPhone
        ? const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 48)))
        : null;
    final button = _refresh
        ? OutlinedButton.icon(
            onPressed: onRead,
            icon: Icon(icon),
            label: Text(S.of(context).refresh),
            style: style,
          )
        : FilledButton.icon(
            onPressed: onRead,
            icon: Icon(icon, size: 18),
            label: Text(S.of(context).readDevice),
            style: style,
          );
    return iPhone ? Center(child: button) : button;
  }
}

class PollCanoKeyScreen extends StatelessWidget {
  const PollCanoKeyScreen({
    super.key,
    this.onRead,
    this.allowRetry = false,
    this.previouslyRead = false,
  });
  final Future<void> Function()? onRead;
  final bool allowRetry, previouslyRead;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: SmartCard.readers,
    builder: (context, _) {
      final s = S.of(context);
      final t = Theme.of(context);
      final web = isWeb();
      final canRead = onRead != null && (Hints.canRead || allowRetry);
      final nfc =
          SmartCard.readers.external ||
          isAndroidApp() ||
          (isIOSApp() && !AppleDevice.isIPad);
      final error =
          isDesktop() &&
          !SmartCard.readers.external &&
          SmartCard.connectionError != null;
      final disconnected =
          previouslyRead &&
          (web || isDesktop()) &&
          !nfc &&
          SmartCard.connectionType == ConnectionType.none &&
          SmartCard.connectedSerial == null;
      final icon = nfc ? LucideIcons.nfc : LucideIcons.usb;
      return AppStatus(
        icon: error ? LucideIcons.shieldAlert : icon,
        color: error
            ? t.colorScheme.error
            : nfc
            ? t.colorScheme.touch
            : t.colorScheme.info,
        title: disconnected ? s.deviceDisconnected : s.readKey,
        description: Hints.pollCanoKeyPrompt,
        action: canRead ? ReadDeviceButton(icon: icon, onRead: onRead!) : null,
        footer: web && canRead
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.missingDevice, style: t.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(
                    s.checkUsb,
                    style: t.textTheme.bodyMedium!.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              )
            : null,
      );
    },
  );
}
