import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/localization/hints.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AppletDisabledScreen extends StatelessWidget {
  const AppletDisabledScreen({super.key, required this.message, this.onRead});
  final VoidCallback? onRead;
  final String message;
  @override
  Widget build(BuildContext context) => AppStatus(
    icon: LucideIcons.shieldAlert,
    color: Theme.of(context).colorScheme.attention,
    title: message,
    action: onRead != null && Hints.canRead
        ? OutlinedButton.icon(
            onPressed: onRead,
            icon: const Icon(LucideIcons.refreshCw),
            label: Text(S.of(context).refresh),
          )
        : null,
  );
}
