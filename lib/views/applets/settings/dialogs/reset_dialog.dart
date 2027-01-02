import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/base_dialog.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:flutter/material.dart';

class ResetDialog extends BaseDialog {
  final Applet? applet;
  final String? action;
  final bool air;
  final Future<void> Function() onReset;

  const ResetDialog({
    super.key,
    this.applet,
    this.action,
    this.air = false,
    required this.onReset,
  });

  static Future<void> show({
    Applet? applet,
    String? action,
    bool air = false,
    required Future<void> Function() onReset,
  }) {
    return AppDialog.show(
      ResetDialog(applet: applet, action: action, air: air, onReset: onReset),
    );
  }

  @override
  State<ResetDialog> createState() => _ResetDialogState();
}

class _ResetDialogState extends BaseDialogState<ResetDialog> {
  @override
  Widget buildDialogContent() {
    final title = widget.applet == null
        ? S.of(context).settingsResetTitle
        : widget.action ?? S.of(context).reset;
    final prompt = widget.applet != null
        ? S.of(context).settingsResetApplet(widget.applet!.name)
        : widget.air
        ? S.of(context).settingsResetAirPrompt
        : S.of(context).settingsResetAllPrompt;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppDialogHeader(title: title, showClose: false),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Text(
            prompt,
            style: Theme.of(context).textTheme.bodyLarge!.copyWith(height: 1.7),
          ),
        ),
        const SizedBox(height: 12),
        AppDialogActions(
          children: [
            AppDialogAction(
              autofocus: true,
              label: S.of(context).cancel,
              onPressed: () => Navigator.pop(context),
              secondary: true,
              destructive: false,
            ),
            AppDialogAction(
              label: widget.applet == null
                  ? S.of(context).settingsResetConfirm
                  : title,
              onPressed: widget.onReset,
              secondary: false,
              destructive: true,
            ),
          ],
        ),
      ],
    );
  }
}
