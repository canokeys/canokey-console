import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/spacing.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class StorageUsageDialog extends StatelessWidget {
  final StorageUsage storageUsage;

  const StorageUsageDialog({super.key, required this.storageUsage});

  static Future<void> show(StorageUsage storageUsage) {
    return AppDialog.show(StorageUsageDialog(storageUsage: storageUsage));
  }

  @override
  Widget build(BuildContext context) {
    final usedBytes = storageUsage.usedKiB * 1024;
    final totalBytes = storageUsage.totalKiB * 1024;
    final slices = _buildSlices(usedBytes, totalBytes);

    return AppDialogSurface(
      child: SizedBox(
        width: AppDialogWidth.medium,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppDialogHeader(title: S.of(context).settingsStorageUsage),
              Flexible(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: Spacing.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (totalBytes > 0)
                          LinearProgressIndicator(
                            value: (usedBytes / totalBytes).clamp(0.0, 1.0),
                            minHeight: 6,
                            borderRadius: ConsoleStyle.control,
                            backgroundColor: Theme.of(context).colorScheme.edge,
                          ),
                        Spacing.height(16),
                        Center(
                          child: Text(
                            '${storageUsage.usedKiB} / ${storageUsage.totalKiB} KiB',
                            style: Theme.of(context).textTheme.bodyMedium!
                                .copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (slices.isNotEmpty) ...[
                          Spacing.height(16),
                          ...slices.map(
                            (slice) => _StorageRow(
                              label: slice.label,
                              value: _formatBytes(slice.bytes),
                              approximate: slice.approximate,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              AppDialogActions(
                children: [
                  AppDialogAction(
                    label: S.of(context).close,
                    onPressed: () => Navigator.pop(context),
                    secondary: true,
                    destructive: false,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<_StorageUsageSlice> _buildSlices(int usedBytes, int totalBytes) {
    final slices = <_StorageUsageSlice>[];
    var attributedBytes = 0;

    for (final usage in storageUsage.applets) {
      if (usage.logicalBytes <= 0) {
        continue;
      }
      attributedBytes += usage.logicalBytes;
      slices.add(
        _StorageUsageSlice(
          label: usage.name,
          bytes: usage.logicalBytes,
          approximate: usage.hasMissingSources,
        ),
      );
    }

    final unattributedUsedBytes = usedBytes - attributedBytes;
    if (unattributedUsedBytes > 0) {
      slices.add(
        _StorageUsageSlice(
          label: S.of(Get.context!).other,
          bytes: unattributedUsedBytes,
        ),
      );
    }

    final freeBytes = totalBytes - usedBytes;
    if (freeBytes > 0) {
      slices.add(
        _StorageUsageSlice(
          label: S.of(Get.context!).settingsStorageFree,
          bytes: freeBytes,
        ),
      );
    }

    return slices;
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1024) {
      final kib = bytes / 1024;
      return '${kib.toStringAsFixed(kib >= 10 ? 0 : 1)} KiB';
    }
    return '$bytes B';
  }
}

class _StorageRow extends StatelessWidget {
  final String label;
  final String value;
  final bool approximate;

  const _StorageRow({
    required this.label,
    required this.value,
    this.approximate = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: Spacing.bottom(8),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Flexible(
            child: Text(
              '${approximate ? '~ ' : ''}$value',
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodyMedium!
                  .copyWith(fontFamily: ConsoleStyle.mono),
            ),
          ),
        ],
      ),
    );
  }
}

class _StorageUsageSlice {
  final String label;
  final int bytes;
  final bool approximate;

  const _StorageUsageSlice({
    required this.label,
    required this.bytes,
    this.approximate = false,
  });
}
