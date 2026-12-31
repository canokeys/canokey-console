import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/base_dialog.dart';
import 'package:canokey_console/models/webauthn.dart';
import 'package:flutter/material.dart';

class WebAuthnDeleteDialog extends BaseDialog {
  final WebAuthnItem item;
  final Function onDelete;
  final bool showId;

  const WebAuthnDeleteDialog({
    super.key,
    required this.item,
    required this.onDelete,
    this.showId = false,
  });

  @override
  bool get managesOwnScrolling => true;

  static Future<void> show(
    WebAuthnItem item,
    Function onDelete, {
    bool showId = false,
  }) {
    return AppDialog.show(
      WebAuthnDeleteDialog(item: item, onDelete: onDelete, showId: showId),
    );
  }

  @override
  State<WebAuthnDeleteDialog> createState() => _WebAuthnDeleteDialogState();
}

class _WebAuthnDeleteDialogState extends BaseDialogState<WebAuthnDeleteDialog> {
  @override
  Widget buildDialogContent() {
    return AppDialogColumn(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppDialogHeader(title: S.of(context).confirmDeleteCredential),
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SelectableText(
                widget.item.rpId,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (widget.item.userDisplayName.isNotEmpty &&
                  widget.item.userDisplayName != widget.item.userName)
                SelectableText(widget.item.userDisplayName),
              if (widget.item.userName.isNotEmpty)
                SelectableText(widget.item.userName),
              if (widget.showId)
                SelectableText(
                  '${S.of(context).webCredentialId} · ${widget.item.credentialLabel}',
                ),
              const SizedBox(height: 16),
              Text(
                S.of(context).webDeleteWarning,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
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
              label: S.of(context).confirmDeleteCredential,
              onPressed: () => widget.onDelete(),
              secondary: false,
              destructive: true,
            ),
          ],
        ),
      ],
    );
  }
}
