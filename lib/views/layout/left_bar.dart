import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/icp_filing.dart';
import 'package:canokey_console/helper/utils/screenshot_mode.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/views/layout/reader_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/route_manager.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher_string.dart';

class ConsoleDestination {
  const ConsoleDestination(
    this.route,
    this.icon,
    this.label, [
    this.description = '',
  ]);
  final String route, label, description;
  final IconData icon;

  static List<ConsoleDestination> apps(S s) {
    final device = SmartCard.device.value;
    return [
      ConsoleDestination(
        '/applets/webauthn',
        LucideIcons.key,
        'WebAuthn',
        s.taskWebAuthn,
      ),
      ConsoleDestination('/applets/oath', LucideIcons.timer, 'OTP', s.taskOtp),
      if (device?.pass != false)
        ConsoleDestination(
          '/applets/pass',
          LucideIcons.keyboard,
          'Pass',
          s.taskPass,
        ),
      ConsoleDestination(
        '/applets/piv',
        LucideIcons.creditCard,
        'PIV',
        s.taskPiv,
      ),
      ConsoleDestination(
        '/applets/openpgp',
        LucideIcons.lock,
        'OpenPGP',
        s.taskOpenPgp,
      ),
      if (device?.ndef != false)
        ConsoleDestination(
          '/applets/ndef',
          LucideIcons.nfc,
          'NFC Tag',
          s.taskNdef,
        ),
    ];
  }
}

class LeftBar extends StatelessWidget {
  final bool isCondensed;
  final Future<bool> Function()? beforeLeave;
  final VoidCallback? onToggle;
  const LeftBar({
    super.key,
    this.isCondensed = false,
    this.beforeLeave,
    this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final s = S.of(context);
    Widget item(ConsoleDestination entry) {
      final selected = Get.currentRoute == entry.route;
      final color = selected ? c.link : c.onSurfaceVariant;
      final tile = TextButton(
        onPressed: () async {
          if (selected) {
            if (Scaffold.maybeOf(context)?.isDrawerOpen == true) {
              Navigator.pop(context);
            }
            return;
          }
          if (beforeLeave != null && !await beforeLeave!()) return;
          if (context.mounted) Get.offNamed(entry.route);
        },
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          padding: EdgeInsets.symmetric(
            horizontal: isCondensed ? 0 : 16,
            vertical: 8,
          ),
          foregroundColor: color,
          backgroundColor: selected ? c.primaryContainer : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(entry.icon, size: 19, color: c.appIcon(entry.route)),
            if (!isCondensed) ...[
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  entry.label,
                  style: theme.textTheme.bodyLarge!.copyWith(
                    color: selected ? c.link : c.onSurface,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
      return Semantics(
        selected: selected,
        child: isCondensed ? Tooltip(message: entry.label, child: tile) : tile,
      );
    }

    final toggle = IconButton(
      tooltip: isCondensed ? s.expandNav : s.collapseNav,
      onPressed: onToggle,
      icon: const Icon(LucideIcons.panelLeft),
    );
    return SizedBox(
      width: isCondensed ? 72 : 232,
      child: Material(
        color: c.surfaceContainer,

        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(
                        top: onToggle == null ? 16 : 28,
                        bottom: 16,
                      ),
                      child: isCondensed
                          ? toggle
                          : Row(
                              children: [
                                const SizedBox(width: 12),
                                Image.asset(
                                  'assets/images/logo/logo_icon_dark.png',
                                  height: 32,
                                  width: 32,
                                  excludeFromSemantics: true,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'CanoKey',
                                    // Keep the wordmark together beside the fixed logo.
                                    textScaler: MediaQuery.textScalerOf(context)
                                        .clamp(maxScaleFactor: 1.15),
                                    style: theme.textTheme.titleLarge!.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (onToggle != null) toggle,
                              ],
                            ),
                    ),
                    item(ConsoleDestination('/', LucideIcons.home, s.home)),
                    if (!isCondensed)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Text(
                          s.applets,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ValueListenableBuilder(
                      valueListenable: SmartCard.device,
                      builder: (context, _, _) => Column(
                        children: ConsoleDestination.apps(s).map(item).toList(),
                      ),
                    ),
                    const Divider(height: 32, indent: 12, endIndent: 12),
                    item(
                      ConsoleDestination(
                        '/settings',
                        LucideIcons.settings2,
                        s.settings,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!ScreenshotMode.enabled) ...[
              const Divider(indent: 24, endIndent: 24),
              if (!kIsWeb)
                ReaderSelector(condensed: isCondensed)
              else
                ValueListenableBuilder(
                  valueListenable: SmartCard.device,
                  builder: (context, device, _) {
                    final model = connectedUsbModel;
                    final label = model ?? 'WebUSB';
                    final status = model != null
                        ? 'WebUSB'
                        : SmartCard.connectedSerial == null
                        ? s.waitingToRead
                        : null;
                    final icon = Icon(
                      LucideIcons.usb,
                      color: model != null ? c.brand : c.info,
                    );
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 24,
                      ),
                      child: isCondensed
                          ? Tooltip(
                              message: [label, ?status].join(' · '),
                              child: icon,
                            )
                          : Row(
                              children: [
                                icon,
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        label,
                                        style: theme.textTheme.titleSmall,
                                      ),
                                      if (status != null)
                                        Text(
                                          status,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                    );
                  },
                ),
            ],
            if (kIsWeb && icpFilingNumber() != null)
              TextButton(
                onPressed: () async {
                  if (await canLaunchUrlString(icpFilingUrl)) {
                    await launchUrlString(
                      icpFilingUrl,
                      mode: LaunchMode.externalApplication,
                    );
                  }
                },
                child: isCondensed
                    ? Tooltip(
                        message: icpFilingNumber()!,
                        child: const Icon(LucideIcons.info),
                      )
                    : Text(
                        icpFilingNumber()!,
                        style: theme.textTheme.bodySmall,
                      ),
              ),
          ],
        ),
      ),
    );
  }
}
