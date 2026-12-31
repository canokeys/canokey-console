import 'package:canokey_console/controller/applets/oath/oath_controller.dart';
import 'package:canokey_console/models/oath.dart';
import 'package:canokey_console/views/applets/oath/widgets/oath_item_card.dart';
import 'package:canokey_console/views/layout/credential_list.dart';
import 'package:flutter/material.dart';

class OathAccountList extends StatelessWidget {
  const OathAccountList({
    super.key,
    required this.accounts,
    required this.controller,
  });
  final Map<String, OathItem> accounts;
  final OathController controller;

  @override
  Widget build(BuildContext context) {
    return CredentialList(
      rows: [
        for (final entry in accounts.entries)
          OathItemCard(
            key: ValueKey(entry.key),
            name: entry.key,
            item: entry.value,
            controller: controller,
          ),
      ],
    );
  }
}
