import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:canokey_console/helper/widgets/search_box.dart';
import 'package:canokey_console/views/layout/layout.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ListTools extends StatelessWidget {
  const ListTools({
    super.key,
    required this.query,
    required this.alphabetical,
    required this.hint,
    required this.refresh,
  });
  final RxString query;
  final RxBool alphabetical;
  final String hint;
  final VoidCallback refresh;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final compact =
        ConsoleWidth.of(context) == ConsoleWidth.phone ||
        MediaQuery.textScalerOf(context).scale(14) > 17;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: SearchBox(
                  query: query,
                  hintText:
                      MediaQuery.textScalerOf(context).scale(14) > 20 ||
                          MediaQuery.sizeOf(context).width < 360
                      ? s.search
                      : hint,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Obx(() {
            final label = alphabetical.value ? s.orderName : s.orderCard;
            const icon = Icon(LucideIcons.arrowDownUp, size: 18);
            return PopupMenuButton<bool>(
              tooltip: label,
              initialValue: alphabetical.value,
              icon: compact ? icon : null,
              style: compact
                  ? IconButton.styleFrom(minimumSize: const Size(48, 40))
                  : null,
              onSelected: (value) => alphabetical.value = value,
              itemBuilder: (_) => [
                CheckedPopupMenuItem(
                  value: false,
                  checked: !alphabetical.value,
                  child: Text(s.orderCard),
                ),
                CheckedPopupMenuItem(
                  value: true,
                  checked: alphabetical.value,
                  child: Text(s.orderName),
                ),
              ],
              child: compact
                  ? null
                  : Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Ink(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .secondaryContainer,
                          borderRadius: ConsoleStyle.control,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            icon,
                            const SizedBox(width: 8),
                            Text(
                              label,
                              style: Theme.of(context).textTheme.labelLarge!
                                  .copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSecondaryContainer,
                                  ),
                            ),
                            const SizedBox(width: 16),
                            const Icon(LucideIcons.chevronDown, size: 14),
                          ],
                        ),
                      ),
                    ),
            );
          }),
          if (!compact && (isIOSApp() || isWeb())) ...[
            const SizedBox(width: 8),
            IconButton(
              style: IconButton.styleFrom(minimumSize: const Size(48, 40)),
              tooltip: s.refresh,
              onPressed: refresh,
              icon: const Icon(LucideIcons.refreshCw),
            ),
          ],
        ],
      ),
    );
  }
}

class ListMessage extends StatelessWidget {
  const ListMessage({super.key, required this.query, required this.message});
  final RxString query;
  final String message;
  @override
  Widget build(BuildContext context) => AppStatus(
    icon: query.value.isEmpty ? LucideIcons.info : LucideIcons.search,
    title: message,
    action: query.value.isEmpty
        ? null
        : OutlinedButton(
            onPressed: () => query.value = '',
            child: Text(S.of(context).clearSearch),
          ),
  );
}
