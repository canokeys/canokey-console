import 'package:canokey_console/controller/applets/webauthn/webauthn_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/storage/local_storage.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/widgets/applet_disabled_screen.dart';
import 'package:canokey_console/helper/widgets/poll_canokey_screen.dart';
import 'package:canokey_console/models/webauthn.dart';
import 'package:canokey_console/views/applets/webauthn/widgets/top_actions.dart';
import 'package:canokey_console/views/applets/webauthn/widgets/webauthn_credential_list.dart';
import 'package:canokey_console/views/layout/layout.dart';
import 'package:canokey_console/views/layout/list_tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class WebAuthnPage extends StatefulWidget {
  const WebAuthnPage({super.key});

  @override
  State<WebAuthnPage> createState() => _WebAuthnPageState();
}

class _WebAuthnPageState extends State<WebAuthnPage> {
  final WebAuthnController controller = Get.put(WebAuthnController());
  final RxString searchText = ''.obs;
  final RxBool sortAlphabetically = false.obs;

  late final Worker _sortWorker;

  @override
  void initState() {
    super.initState();
    Get.put(searchText, tag: 'webauthn_search');
    Get.put(sortAlphabetically, tag: 'webauthn_sort');

    // Load saved preference
    sortAlphabetically.value = LocalStorage.getWebAuthnSortAlphabetically();

    // Save preference when it changes
    _sortWorker = ever(sortAlphabetically, (bool value) {
      LocalStorage.setWebAuthnSortAlphabetically(value);
    });
  }

  @override
  void dispose() {
    _sortWorker.dispose();
    Get.delete<RxString>(tag: 'webauthn_search');
    Get.delete<RxBool>(tag: 'webauthn_sort');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      GetBuilder(init: controller, builder: (_) => _buildLayout(context));

  Widget _buildLayout(BuildContext context) {
    return Layout(
      pageWidth: controller.polled && controller.disabledMessage == null
          ? PageWidth.credentials
          : PageWidth.status,
      title: 'WebAuthn',
      onRefresh: controller.refreshData,
      topActions: TopActions(controller: controller),
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (controller.disabledMessage != null) {
      return AppletDisabledScreen(
        message: controller.disabledMessage!,
        onRead: controller.refreshData,
      );
    }
    if (!controller.polled) {
      return PollCanoKeyScreen(
        previouslyRead: controller.sourceSerial != null,
        onRead: controller.refreshData,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTools(
          query: searchText,
          alphabetical: sortAlphabetically,
          hint: S.of(context).webAuthnSearch,
          refresh: controller.refreshData,
        ),
        Obx(() {
          final filteredItems = searchText.value.isEmpty
              ? controller.webAuthnItems
              : controller.webAuthnItems
                    .where(
                      (item) =>
                          item.rpId.toLowerCase().contains(
                            searchText.value.toLowerCase(),
                          ) ||
                          item.userName.toLowerCase().contains(
                            searchText.value.toLowerCase(),
                          ) ||
                          item.userDisplayName.toLowerCase().contains(
                            searchText.value.toLowerCase(),
                          ),
                    )
                    .toList();
          if (filteredItems.isEmpty) {
            return ListMessage(
              message: controller.webAuthnItems.isEmpty
                  ? S.of(context).noCredential
                  : S.of(context).noMatchingCredential,
              query: searchText,
            );
          }
          final items = List<WebAuthnItem>.from(filteredItems);
          if (sortAlphabetically.value) {
            items.sort((a, b) {
              final aRpId = a.rpId.split('.').reversed.toList();
              final bRpId = b.rpId.split('.').reversed.toList();
              if (aRpId.length >= 2) {
                final temp = aRpId[0];
                aRpId[0] = aRpId[1];
                aRpId[1] = temp;
              }
              if (bRpId.length >= 2) {
                final temp = bRpId[0];
                bRpId[0] = bRpId[1];
                bRpId[1] = temp;
              }
              for (int i = 0; i < aRpId.length && i < bRpId.length; i++) {
                final aRpIdChip = aRpId[i];
                final bRpIdChip = bRpId[i];
                if (aRpIdChip != bRpIdChip) {
                  return aRpIdChip.toLowerCase().compareTo(
                    bRpIdChip.toLowerCase(),
                  );
                }
              }
              if (aRpId.length != bRpId.length) {
                return aRpId.length.compareTo(bRpId.length);
              }
              return a.userName.toLowerCase().compareTo(
                b.userName.toLowerCase(),
              );
            });
          }
          return WebAuthnCredentialList(items: items, controller: controller);
        }),
        const SizedBox(height: 16),
        TextButton.icon(
          icon: const Icon(LucideIcons.info, size: 16),
          label: Text(S.of(context).webAuthnMissingCredentials),
          onPressed: () => Prompts.showPrompt(
            S.of(context).webAuthnMissingCredentialsExplanation,
            PromptType.info,
          ),
        ),
      ],
    );
  }
}
