import 'dart:async';

import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:flutter/material.dart';

abstract class BaseDialog extends StatefulWidget {
  const BaseDialog({super.key});

  bool get managesOwnScrolling => false;

  double get contentWidth => AppDialogWidth.compact;
}

abstract class BaseDialogState<T extends BaseDialog> extends State<T> {
  Widget buildDialogContent();

  Widget buildFormContent({
    required String title,
    required Widget description,
    required Widget form,
    required FutureOr<void> Function()? onSubmit,
    String? submitLabel,
    bool destructive = false,
  }) => AppDialogColumn(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppDialogHeader(title: title),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
        child: description,
      ),
      Padding(padding: const EdgeInsets.fromLTRB(24, 14, 24, 12), child: form),
      AppDialogActions(
        children: [
          AppDialogAction(
            label: S.of(context).cancel,
            secondary: true,
            onPressed: () => Navigator.pop(context),
          ),
          AppDialogAction(
            label: submitLabel ?? S.of(context).save,
            destructive: destructive,
            onPressed: onSubmit,
          ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final content = buildDialogContent();
    return AppDialogSurface(
      child: SizedBox(
        width: widget.contentWidth,
        child: widget.managesOwnScrolling
            ? content
            : SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: content,
              ),
      ),
    );
  }
}
