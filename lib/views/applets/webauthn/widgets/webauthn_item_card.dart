import 'package:canokey_console/controller/applets/webauthn/webauthn_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/models/webauthn.dart';
import 'package:canokey_console/views/applets/webauthn/dialogs/delete_dialog.dart';
import 'package:canokey_console/views/applets/webauthn/dialogs/view_user_id_dialog.dart';
import 'package:canokey_console/views/layout/credential_list.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum _CredentialAction { viewUserId, delete }

class WebAuthnItemCard extends StatelessWidget {
  final WebAuthnItem item;
  final WebAuthnController controller;

  const WebAuthnItemCard({
    super.key,
    required this.item,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final ink = Theme.of(context).colorScheme.onSurface;
    final danger = Theme.of(context).colorScheme.error;
    final serial = controller.sourceSerial;
    final title = item.rpId.isEmpty ? S.of(context).passkey : item.rpId;
    final duplicate =
        controller.webAuthnItems
            .where(
              (other) =>
                  other.rpId == item.rpId && other.userName == item.userName,
            )
            .length >
        1;
    final more = PopupMenuButton<_CredentialAction>(
      tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
      position: PopupMenuPosition.under,
      offset: const Offset(0, 8),
      onSelected: (action) {
        if (serial != controller.sourceSerial) {
          Prompts.showCardChanged();
          return;
        }
        switch (action) {
          case _CredentialAction.viewUserId:
            WebAuthnViewUserIdDialog.show(item.userId);
          case _CredentialAction.delete:
            WebAuthnDeleteDialog.show(
              item,
              () => controller.delete(item.credentialId),
              showId: duplicate,
            );
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: _CredentialAction.viewUserId,
          child: Row(
            children: [
              Icon(LucideIcons.user, size: 20, color: ink),
              const SizedBox(width: 14),
              Flexible(
                child: Text(
                  S.of(context).viewUserId,
                  style: Theme.of(context).textTheme.bodyMedium!
                      .copyWith(color: ink),
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: _CredentialAction.delete,
          child: Row(
            children: [
              Icon(LucideIcons.trash2, size: 20, color: danger),
              const SizedBox(width: 14),
              Flexible(
                child: Text(
                  S.of(context).delete,
                  style: Theme.of(context).textTheme.bodyMedium!
                      .copyWith(color: danger),
                ),
              ),
            ],
          ),
        ),
      ],

      icon: const Icon(LucideIcons.moreHorizontal),
    );
    final site = Text(title, style: t.textTheme.titleSmall);
    final initial = ExcludeSemantics(
      child: Container(
        width: 34,
        constraints: const BoxConstraints(minHeight: 34),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: t.colorScheme.infoSoft,
          borderRadius: ConsoleStyle.control,
        ),
        child: Text(
          title.characters.first.toUpperCase(),
          style: t.textTheme.titleSmall!.copyWith(color: t.colorScheme.info),
        ),
      ),
    );
    final secondary = t.textTheme.bodyMedium!.copyWith(
      fontSize: 14,
      color: t.colorScheme.onSurfaceVariant,
    );
    final user = Column(
      spacing: 3,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (item.userDisplayName.isNotEmpty)
          Text(item.userDisplayName, style: t.textTheme.labelLarge),
        if (item.userName.isNotEmpty && item.userName != item.userDisplayName)
          Text(
            item.userName,
            style: item.userDisplayName.isEmpty
                ? t.textTheme.labelLarge
                : secondary,
          ),
        if (duplicate)
          Text(
            item.credentialLabel,
            style: t.textTheme.bodySmall!.copyWith(
              fontFamily: ConsoleStyle.mono,
            ),
          ),
      ],
    );
    final algorithm = item.algorithmLabel;
    final label = algorithm == null || algorithm.isEmpty
        ? null
        : Text(
            algorithm,
            style: t.textTheme.bodySmall!.copyWith(
              fontFamily: ConsoleStyle.mono,
            ),
          );
    return LayoutBuilder(
      builder: (context, box) => Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: credentialInset + const EdgeInsets.symmetric(vertical: 10),
        child: wideCredentials(context, box.maxWidth)
            ? CredentialColumns(
                site: Row(
                  children: [
                    initial,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [site, ?label],
                      ),
                    ),
                  ],
                ),
                user: user,

                actions: more,
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (box.maxWidth >= 340 &&
                      MediaQuery.textScalerOf(context).scale(14) <= 18) ...[
                    initial,
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [site, const SizedBox(height: 4), user, ?label],
                    ),
                  ),
                  more,
                ],
              ),
      ),
    );
  }
}

class CredentialColumns extends StatelessWidget {
  const CredentialColumns({
    super.key,
    required this.site,
    required this.user,

    required this.actions,
  });
  final Widget site, user, actions;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Padding(padding: const EdgeInsets.only(right: 24), child: site),
      ),
      Expanded(
        child: Padding(padding: const EdgeInsets.only(right: 24), child: user),
      ),

      SizedBox(width: 48, child: Center(child: actions)),
    ],
  );
}
