import 'dart:async';

import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/base_dialog.dart';
import 'package:flutter/material.dart';

class DeleteDialog extends BaseDialog {
  final String name;
  final FutureOr<void> Function() onDelete;

  const DeleteDialog({super.key, required this.name, required this.onDelete});

  static Future<void> show({
    required String name,
    required FutureOr<void> Function() onDelete,
  }) {
    return AppDialog.show(DeleteDialog(name: name, onDelete: onDelete));
  }

  @override
  bool get managesOwnScrolling => true;

  @override
  State<DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends BaseDialogState<DeleteDialog> {
  @override
  Widget buildDialogContent() {
    return AppDialogColumn(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppDialogHeader(title: S.of(context).deleteOtpAccount),
        Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            S.of(context).oathDelete(widget.name),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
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
              label: S.of(context).deleteOtpAccount,
              onPressed: widget.onDelete,
              secondary: false,
              destructive: true,
            ),
          ],
        ),
      ],
    );
  }
}
