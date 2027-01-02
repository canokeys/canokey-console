import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/storage/local_storage.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/spacing.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ClearPinCacheDialog extends StatelessWidget {
  const ClearPinCacheDialog({super.key});

  static Future<void> show() {
    return AppDialog.show(const ClearPinCacheDialog());
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogSurface(
      child: SizedBox(
        width: AppDialogWidth.compact,
        child: AppDialogColumn(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppDialogHeader(title: S.of(context).settingsClearPinCache),
            Padding(
              padding: Spacing.all(24),
              child: Text(
                S.of(context).settingsClearPinCachePrompt,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            AppDialogActions(
              children: [
                AppDialogAction(
                  label: S.of(context).cancel,
                  onPressed: () => Navigator.pop(Get.context!),
                  secondary: true,
                  destructive: false,
                ),
                AppDialogAction(
                  label: S.of(context).settingsClearPinCache,
                  onPressed: () async {
                    await LocalStorage.clearPinCache();
                    Prompts.showPrompt(
                      S.current.successfullyChanged,
                      PromptType.success,
                    );
                    Navigator.pop(Get.context!);
                  },
                  secondary: false,
                  destructive: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
