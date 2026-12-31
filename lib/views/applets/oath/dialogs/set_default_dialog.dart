import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/base_dialog.dart';
import 'package:canokey_console/helper/widgets/spacing.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class SetDefaultDialog extends BaseDialog {
  final String name;
  final Function(int slot, bool withEnter) onSetDefault;

  const SetDefaultDialog({
    super.key,
    required this.name,
    required this.onSetDefault,
  });

  @override
  bool get managesOwnScrolling => true;

  static Future<void> show({
    required String name,
    required Function(int slot, bool withEnter) onSetDefault,
  }) {
    return AppDialog.show(
      SetDefaultDialog(name: name, onSetDefault: onSetDefault),
    );
  }

  @override
  State<SetDefaultDialog> createState() => _SetDefaultDialogState();
}

class _SetDefaultDialogState extends BaseDialogState<SetDefaultDialog> {
  static const double _contentPadding = 24;
  static const double _slotLabelWidth = 80;
  static const double _iconSize = 22;

  final slot = 1.obs;
  final withEnter = false.obs;

  Widget _buildSlotSelector() {
    return Row(
      children: [
        SizedBox(
          width: _slotLabelWidth,
          child: Text(
            S.of(context).oathSlot,
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
        Flexible(child: _buildSlotPopupMenu()),
      ],
    );
  }

  Widget _buildSlotPopupMenu() {
    return PopupMenuButton(
      itemBuilder: (context) => [
        _buildPopupMenuItem(S.of(context).passSlotShort, () => slot.value = 1),
        _buildPopupMenuItem(S.of(context).passSlotLong, () => slot.value = 2),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        decoration: BoxDecoration(
          borderRadius: ConsoleStyle.control,
          border: Border.all(color: Theme.of(context).colorScheme.outline),
        ),
        padding: Spacing.xy(12, 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Flexible(
              child: Text(
                slot.value == 1
                    ? S.of(context).passSlotShort
                    : S.of(context).passSlotLong,
                style: Theme.of(context).textTheme.labelMedium!
                    .copyWith(color: Theme.of(context).colorScheme.onSurface),
              ),
            ),
            Container(
              margin: const EdgeInsets.only(left: 4),
              child: Icon(
                Icons.expand_more_outlined,
                size: _iconSize,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem _buildPopupMenuItem(String text, VoidCallback onTap) {
    return PopupMenuItem(
      padding: Spacing.xy(_contentPadding, 8),
      height: 48,
      onTap: onTap,
      child: Text(text, style: Theme.of(context).textTheme.bodySmall),
    );
  }

  Widget _buildEnterCheckbox() {
    return AppDialogCheckbox(
      value: withEnter.value,
      onChanged: (value) => withEnter.value = value!,
      title: Text(
        S.of(context).passSlotWithEnter,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }

  @override
  Widget buildDialogContent() {
    return Obx(
      () => AppDialogColumn(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppDialogHeader(title: S.of(context).oathSetDefault),
          Padding(
            padding: const EdgeInsets.all(_contentPadding),
            child: Column(
              children: [
                Text(
                  S.of(context).oathSetDefaultPrompt(widget.name),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                Spacing.height(_contentPadding),
                _buildSlotSelector(),
                Spacing.height(_contentPadding),
                _buildEnterCheckbox(),
              ],
            ),
          ),
          AppDialogActions(
            children: [
              AppDialogAction(
                label: S.of(context).cancel,
                onPressed: () => Navigator.pop(context),
                secondary: true,
                destructive: false,
              ),
              AppDialogAction(
                label: S
                    .of(context)
                    .slotReplace(
                      slot.value == 1
                          ? S.of(context).passSlotShort
                          : S.of(context).passSlotLong,
                    ),
                onPressed: () =>
                    widget.onSetDefault(slot.value, withEnter.value),
                secondary: false,
                destructive: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
