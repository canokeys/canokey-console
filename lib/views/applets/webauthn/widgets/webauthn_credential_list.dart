import 'package:canokey_console/controller/applets/webauthn/webauthn_controller.dart';
import 'package:canokey_console/models/webauthn.dart';
import 'package:canokey_console/views/applets/webauthn/widgets/webauthn_item_card.dart';
import 'package:canokey_console/views/layout/credential_list.dart';
import 'package:flutter/material.dart';

class WebAuthnCredentialList extends StatelessWidget {
  const WebAuthnCredentialList({
    super.key,
    required this.items,
    required this.controller,
  });
  final List<WebAuthnItem> items;
  final WebAuthnController controller;

  @override
  Widget build(BuildContext context) {
    return CredentialList(
      rows: [
        for (final item in items)
          WebAuthnItemCard(
            key: ValueKey(item.credentialId.join(",")),
            item: item,
            controller: controller,
          ),
      ],
    );
  }
}
