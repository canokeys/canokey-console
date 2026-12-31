import 'package:canokey_console/controller/starter_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/localization/hints.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/helper/utils/apple_device.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/views/layout/layout.dart';
import 'package:canokey_console/views/layout/left_bar.dart';
import 'package:canokey_console/views/layout/reader_selector.dart';
import 'package:canokey_console/views/privacy_consent_dialog.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class StarterScreen extends StatefulWidget {
  const StarterScreen({super.key});

  @override
  State<StarterScreen> createState() => _StarterScreenState();
}

class _StarterScreenState extends State<StarterScreen> {
  late StarterController controller;

  @override
  void initState() {
    controller = Get.put(StarterController());
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      PrivacyConsentDialog.showIfNeeded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context);
    final c = t.colorScheme;
    return Layout(
      compactHeader: true,
      pageWidth: PageWidth.home,
      title: s.homeWelcome,
      child: GetBuilder<StarterController>(
        init: controller,
        builder: (_) => ListenableBuilder(
          listenable: Listenable.merge([SmartCard.device, SmartCard.readers]),
          builder: (context, _) {
            final model = connectedUsbModel;
            final apps = ConsoleDestination.apps(s);
            final external = SmartCard.readers.external;
            final nfc = external || isIOSApp() && !AppleDevice.isIPad;
            final hint = external
                ? Hints.readerStatus(s)
                : nfc
                ? s.homeNfc
                : isAndroidApp()
                ? s.homeAndroid
                : s.homeUsb;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      nfc ? LucideIcons.nfc : LucideIcons.usb,
                      size: 18,
                      color: c.info,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        model == null
                            ? hint
                            : '$model · ${isWeb() ? "WebUSB" : "USB"}',
                        style: t.textTheme.bodyLarge!.copyWith(
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: ConsoleStyle.section),
                Semantics(
                  header: true,
                  child: Text(s.homeSelect, style: t.textTheme.titleMedium),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, box) {
                    final scale =
                        MediaQuery.textScalerOf(context).scale(14) / 14;
                    final columns =
                        box.maxWidth >= 1090 * scale && apps.length == 6
                        ? 3
                        : box.maxWidth >= 690 * scale
                        ? 2
                        : 1;
                    final width = (box.maxWidth - 20 * (columns - 1)) / columns;
                    return Wrap(
                      spacing: 20,
                      runSpacing: 12,
                      children: [
                        for (final entry in apps)
                          SizedBox(
                            width: width,
                            child: _Task(entry: entry),
                          ),
                      ],
                    );
                  },
                ),
                const Divider(height: 48),
                Wrap(
                  runSpacing: 8,
                  spacing: 16,

                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.homeShortcut, style: t.textTheme.titleSmall),
                        const SizedBox(height: 4),
                        Text(
                          s.homePreference,
                          style: t.textTheme.bodyMedium!.copyWith(
                            color: c.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    TextButton.icon(
                      onPressed: () => Get.offNamed('/settings'),
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(LucideIcons.chevronRight, size: 16),
                      label: Text(s.settings),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Task extends StatelessWidget {
  const _Task({required this.entry});
  final ConsoleDestination entry;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = t.colorScheme;
    final accent = c.appIcon(entry.route);
    return TextButton(
      onPressed: () => Get.offNamed(entry.route),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        backgroundColor: c.surface,
        minimumSize: const Size(48, 88),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: .1),
              borderRadius: ConsoleStyle.control,
            ),
            child: Icon(entry.icon, size: 21, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.label, style: t.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  entry.description,
                  style: t.textTheme.bodyMedium!.copyWith(
                    color: c.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(LucideIcons.chevronRight, color: c.muted, size: 16),
        ],
      ),
    );
  }
}
