import 'package:canokey_console/controller/applets/settings/settings_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/localization/hints.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/helper/utils/screenshot_mode.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:canokey_console/helper/widgets/poll_canokey_screen.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:canokey_console/views/applets/settings/widgets/action_card.dart';
import 'package:canokey_console/views/applets/settings/widgets/info_card.dart';
import 'package:canokey_console/views/applets/settings/widgets/other_settings_card.dart';
import 'package:canokey_console/views/applets/settings/widgets/settings_card.dart';
import 'package:canokey_console/views/layout/layout.dart';
import 'package:canokey_console/views/layout/top_bar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _controller = Get.put(SettingsController());

  @override
  void initState() {
    super.initState();
    if (isWeb() && !ScreenshotMode.enabled) {
      // onReady runs once per controller, not once per page entry. A retained
      // controller must still read the current card when this page is mounted.
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        try {
          await _controller.refreshData();
        } catch (error, stack) {
          _controller.log.w(
            'Failed to refresh settings on page entry',
            error: error,
            stackTrace: stack,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Layout(
      pageWidth: MediaQuery.textScalerOf(context).scale(14) > 18
          ? PageWidth.form
          : PageWidth.settings,
      title: s.settings,
      onRefresh: _controller.refreshData,
      topActions: GetBuilder(
        init: _controller,
        builder: (_) => _controller.polled && Hints.canRead
            ? TopBarRefreshButton(onPressed: _controller.refreshData)
            : const SizedBox.shrink(),
      ),
      child: GetBuilder(
        init: _controller,
        builder: (_) {
          final showNfcSound =
              isAndroidApp() &&
              (!_controller.polled || (_controller.key.features?.nfc ?? true));
          final device = _controller.polled
              ? InfoCard(canokey: _controller.key)
              : _UnreadInfo(read: _controller.refreshData);
          final settings = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ConsoleStyle.section,
            children: [
              if (_controller.polled) ...[
                SettingsCard(controller: _controller),
                if (_controller.key.getFunctionSet().contains(
                  Func.changeAdminPin,
                ))
                  ActionCard(
                    controller: _controller,
                    group: DeviceActions.security,
                  ),
              ],
              OtherSettingsCard(showNfcSound: showNfcSound),
              ActionCard(
                controller: _controller,
                group: DeviceActions.recovery,
              ),
            ],
          );
          return LayoutBuilder(
            builder: (context, box) {
              if (box.maxWidth < 840) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: ConsoleStyle.section,
                  children: [device, settings],
                );
              }
              final summaryWidth = (box.maxWidth * .40).clamp(350.0, 454.0);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: (box.maxWidth - summaryWidth - ConsoleStyle.gutter)
                        .clamp(0.0, 680.0),
                    child: settings,
                  ),
                  const SizedBox(width: ConsoleStyle.gutter),
                  SizedBox(width: summaryWidth, child: device),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _UnreadInfo extends StatelessWidget {
  const _UnreadInfo({required this.read});
  final VoidCallback read;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = S.of(context);
    final prompt = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.settingsInfo, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(
          isWeb() ? s.settingsRead : Hints.pollCanoKeyPrompt,
          style: theme.textTheme.bodyMedium!.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    final button = ReadDeviceButton(
      onRead: read,
      icon: isWeb() ? Icons.usb : LucideIcons.nfc,
    );
    return AppletPanel(
      child: LayoutBuilder(
        builder: (context, box) {
          if (!Hints.canRead) return prompt;
          return box.maxWidth > 600 &&
                  MediaQuery.textScalerOf(context).scale(14) < 19
              ? Row(
                  children: [
                    Expanded(child: prompt),
                    const SizedBox(width: 16),
                    button,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [prompt, const SizedBox(height: 12), button],
                );
        },
      ),
    );
  }
}
