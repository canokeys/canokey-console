import 'package:canokey_console/controller/applets/ndef/ndef_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/applet_disabled_screen.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:canokey_console/helper/widgets/poll_canokey_screen.dart';
import 'package:canokey_console/helper/widgets/spacing.dart';
import 'package:canokey_console/models/ndef.dart';
import 'package:canokey_console/views/applets/ndef/dialogs/ndef_record_dialog.dart';
import 'package:canokey_console/views/applets/settings/dialogs/switch_dialog.dart';
import 'package:canokey_console/views/layout/layout.dart';
import 'package:canokey_console/views/layout/top_bar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ndef/ndef.dart';

class NdefPage extends StatefulWidget {
  const NdefPage({super.key});

  @override
  State<NdefPage> createState() => _NdefPageState();
}

class _NdefPageState extends State<NdefPage> {
  final NdefController _controller = Get.put(NdefController());

  // The controller also sets writing during refresh and read-only changes.
  bool _saving = false;
  Future<void> _save() async {
    _saving = true;
    try {
      await _controller.save();
    } finally {
      _saving = false;
    }
  }

  Future<bool> _beforeLeave() async {
    if (_controller.writing) return false;
    if (!_controller.dirty) return true;
    final s = S.of(context);
    return await AppDialog.show<bool>(
          AppConfirmationDialog(
            title: s.ndefUnsavedChanges,
            message: s.leaveDraft,
            cancelLabel: s.keepEditing,
            confirmLabel: s.discardChanges,
            destructive: true,
          ),
        ) ==
        true;
  }

  Future<void> _refresh() async {
    if (_controller.writing) return;
    if (!_controller.dirty) {
      await _controller.refreshData();
      return;
    }
    final s = S.of(context);
    final discard = await AppDialog.show<bool>(
      AppConfirmationDialog(
        title: s.ndefUnsavedChanges,
        message: s.ndefDiscardDraftDescription,
        confirmLabel: s.refresh,
        cancelLabel: s.keepEditing,
        destructive: true,
      ),
    );
    if (discard == true && mounted && !_controller.writing) {
      await _controller.discardDraftAndRefresh();
    }
  }

  void _showReadOnlySetting(String serial) {
    SwitchDialog.show(
      title: S.of(context).settingsNDEFReadonly,
      initialValue: _controller.readOnly,
      onConfirm: (value) async {
        final saved = await _controller.changeReadOnly(
          value,
          expectedSerial: serial,
        );
        if (saved && mounted) Navigator.of(context, rootNavigator: true).pop();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final mobile = ConsoleWidth.of(context) == ConsoleWidth.phone;
    return GetBuilder<NdefController>(
      builder: (_) => PopScope(
        canPop: !_controller.dirty && !_controller.writing,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop || !await _beforeLeave() || !context.mounted) return;
          final navigator = Navigator.of(context);
          if (navigator.canPop()) {
            navigator.pop(result);
          } else {
            // Applet navigation replaces the root. Never pop the last route.
            Get.offNamed('/');
          }
        },
        child: _buildLayout(context, mobile),
      ),
    );
  }

  Widget _buildLayout(BuildContext context, bool mobile) {
    return Layout(
      pageWidth: _controller.polled && _controller.disabledMessage == null
          ? PageWidth.standard
          : PageWidth.status,
      beforeLeave: _beforeLeave,
      footer: Builder(
        builder: (context) {
          if (!_controller.dirty) return const SizedBox.shrink();
          return Material(
            elevation: 0,
            color: Theme.of(context).colorScheme.canvas,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 0,
                  vertical: 12,
                ),
                child: _buildFooter(
                  mobile || MediaQuery.textScalerOf(context).scale(14) > 20,
                ),
              ),
            ),
          );
        },
      ),
      title: mobile ? 'NFC Tag' : S.of(context).ndefTagContent,
      onRefresh: _refresh,
      topActions: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_controller.cardSerial case final serial?
              when _controller.polled && _controller.disabledMessage == null)
            IconButton(
              tooltip: S.of(context).settingsNDEFReadonly,
              onPressed: _controller.writing
                  ? null
                  : () => _showReadOnlySetting(serial),
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              icon: Icon(LucideIcons.settings),
            ),
          if (_controller.disabledMessage == null &&
              ((_controller.polled && (isWeb() || isIOSApp())) ||
                  _controller.dirty))
            TopBarRefreshButton(onPressed: _refresh),
        ],
      ),
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_controller.disabledMessage != null) {
      return AppletDisabledScreen(
        message: _controller.disabledMessage!,
        onRead: _refresh,
      );
    }
    if (!_controller.polled) {
      return PollCanoKeyScreen(
        previouslyRead: _controller.cardSerial != null,
        onRead: _refresh,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxWidth < 640 ||
            MediaQuery.textScalerOf(context).scale(14) > 20;
        return IgnorePointer(
          ignoring: _controller.writing,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildOverview(),
              const SizedBox(height: 20),
              _buildRecordHeader(),
              const SizedBox(height: 8),
              if (_controller.decodeError != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: _buildNotice(
                    LucideIcons.shieldAlert,
                    _controller.decodeError!,
                    Theme.of(context).colorScheme.error,
                  ),
                )
              else if (_controller.records.isEmpty)
                _buildEmptyState()
              else
                for (
                  var index = 0;
                  index < _controller.records.length;
                  index++
                ) ...[
                  if (index > 0)
                    const Divider(height: 7, indent: 46, endIndent: 12),
                  _buildRecord(index, compact),
                ],
              if (!_controller.dirty) ...[
                const SizedBox(height: 16),
                _buildFooter(compact),
              ],
            ],
          ),
        );
      },
    );
  }

  Color get _ink => Theme.of(context).colorScheme.onSurface;
  Color get _muted => Theme.of(context).colorScheme.onSurfaceVariant;
  Widget _buildOverview() {
    final t = Theme.of(context);
    final c = t.colorScheme;
    final s = S.of(context);
    final used = _controller.messageLength;
    final total = _controller.maxMessageLength;
    final readOnly = _controller.readOnly;
    final tone = readOnly ? c.attention : c.link;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  readOnly ? LucideIcons.fileLock : LucideIcons.pencil,
                  color: tone,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    readOnly ? s.ndefReadOnlyStatus : s.ndefWritable,
                    style: t.textTheme.titleSmall!.copyWith(color: tone),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 12,
              children: [
                Text(s.ndefCapacity, style: t.textTheme.bodyMedium),
                Text(
                  s.ndefBytesUsed(used, total),
                  style: t.textTheme.bodyMedium!.copyWith(
                    color: _controller.exceedsCapacity ? c.error : _muted,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        LinearProgressIndicator(
          value: total <= 0 ? 0 : (used / total).clamp(0.0, 1.0),
          minHeight: 5,
          borderRadius: ConsoleStyle.control,
          color: _controller.exceedsCapacity ? c.error : c.tag,
          backgroundColor: c.edge,
        ),
        if (readOnly) ...[
          const SizedBox(height: 12),
          _buildNotice(LucideIcons.fileLock, s.ndefReadOnlyDescription, tone),
        ],
      ],
    );
  }

  Widget _buildRecordHeader() {
    final heading = Text(
      S.of(context).ndefRecords,
      style: Theme.of(context).textTheme.titleMedium,
    );
    final addButton = FilledButton.icon(
      style: _controller.dirty
          ? FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
              foregroundColor: Theme.of(context)
                  .colorScheme
                  .onSecondaryContainer,
              minimumSize: const Size(48, 40),
            )
          : null,
      onPressed: _controller.canEdit ? () => _openEditor() : null,
      icon: const Icon(LucideIcons.plus, size: 18),
      label: Text(S.of(context).ndefAddRecord),
    );
    return Wrap(
      spacing: 18,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [heading, addButton],
    );
  }

  String _recordTypeLabel(NDEFRecord record) {
    final s = S.of(context);
    if (record.editableType == NdefEditableRecordType.phone) return s.ndefPhone;
    if (record.editableType == NdefEditableRecordType.contact) {
      return s.ndefContact;
    }
    return switch (record) {
      UriRecord() => s.ndefUri,
      TextRecord() => s.ndefText,
      SmartPosterRecord() => s.ndefSmartPoster,
      WifiRecord() => s.ndefWifi,
      BluetoothEasyPairingRecord() => s.ndefBluetoothClassic,
      BluetoothLowEnergyRecord() => s.ndefBluetoothLowEnergy,
      AbsoluteUriRecord() => s.ndefAbsoluteUri,
      AARRecord() => s.ndefAndroidApplication,
      DeviceInformationRecord() => s.ndefDeviceInformation,
      SignatureRecord() => s.ndefSignature,
      HandoverRecord() => s.ndefHandover,
      _ => switch (record.tnf) {
        TypeNameFormat.empty => s.ndefTnfEmpty,
        TypeNameFormat.unknown => s.ndefTnfUnknown,
        TypeNameFormat.absoluteURI => s.ndefAbsoluteUri,
        _ => record.displayType,
      },
    };
  }

  Widget _buildRecord(int index, bool compact) {
    final record = _controller.records[index];
    final editable = record.editableType != null && _controller.canEdit;
    final summary = record.summary;
    final icon = switch (record.editableType) {
      NdefEditableRecordType.uri => LucideIcons.link,
      NdefEditableRecordType.text => LucideIcons.text,
      NdefEditableRecordType.phone => LucideIcons.phone,
      NdefEditableRecordType.contact => LucideIcons.contact,
      NdefEditableRecordType.wifi => LucideIcons.wifi,
      NdefEditableRecordType.androidApplication => LucideIcons.package,
      NdefEditableRecordType.custom => LucideIcons.binary,
      null => LucideIcons.fileText,
    };

    return Padding(
      padding: ConsoleStyle.rowInset,
      child: Row(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.tag, size: 20),
          Spacing.width(14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  summary.isEmpty ? _recordTypeLabel(record) : summary,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (summary.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    _recordTypeLabel(record),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          if (_controller.canEdit) ...[
            if (!compact && editable)
              _recordAction(
                S.of(context).ndefEditRecord,
                LucideIcons.pencil,
                () => _openEditor(index: index),
              ),
            _recordMenu(index, compact && editable),
          ],
        ],
      ),
    );
  }

  Widget _recordMenu(int index, bool editable) {
    return PopupMenuButton<_RecordAction>(
      tooltip: S.of(context).actions,
      icon: const Icon(LucideIcons.moreHorizontal, size: 19),
      onSelected: (action) {
        switch (action) {
          case _RecordAction.moveUp:
            _controller.moveRecord(index, index - 1);
          case _RecordAction.moveDown:
            _controller.moveRecord(index, index + 1);
          case _RecordAction.edit:
            _openEditor(index: index);
          case _RecordAction.delete:
            _controller.removeRecord(index);
        }
      },
      itemBuilder: (context) => [
        _recordMenuItem(
          _RecordAction.moveUp,
          LucideIcons.arrowUp,
          S.of(context).ndefMoveUp,
          enabled: index > 0,
        ),
        _recordMenuItem(
          _RecordAction.moveDown,
          LucideIcons.arrowDown,
          S.of(context).ndefMoveDown,
          enabled: index < _controller.records.length - 1,
        ),
        if (editable)
          _recordMenuItem(
            _RecordAction.edit,
            LucideIcons.pencil,
            S.of(context).ndefEditRecord,
          ),
        _recordMenuItem(
          _RecordAction.delete,
          LucideIcons.trash2,
          S.of(context).delete,
          color: Theme.of(context).colorScheme.error,
        ),
      ],
    );
  }

  PopupMenuItem<_RecordAction> _recordMenuItem(
    _RecordAction value,
    IconData icon,
    String text, {
    bool enabled = true,
    Color? color,
  }) {
    return PopupMenuItem(
      value: value,
      enabled: enabled,
      child: Row(
        children: [
          Icon(icon, size: 18, color: enabled ? color : null),
          Spacing.width(12),
          Flexible(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium!
                  .copyWith(color: enabled ? color : null),
            ),
          ),
        ],
      ),
    );
  }

  Widget _recordAction(
    String tooltip,
    IconData icon,
    VoidCallback? onPressed, {
    Color? color,
  }) {
    return Tooltip(
      message: tooltip,
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon, size: 18, color: onPressed == null ? null : color),
      ),
    );
  }

  Widget _buildEmptyState() => AppStatus(
    icon: LucideIcons.tag,
    color: Theme.of(context).colorScheme.tag,
    title: S.of(context).ndefNoRecords,
    description: S.of(context).ndefNoRecordsDescription,
  );

  Widget _buildFooter(bool mobile) {
    final status = _saving && _controller.writing
        ? S.of(context).ndefWriting
        : _controller.exceedsCapacity
        ? S.of(context).ndefCapacityExceeded
        : _controller.dirty
        ? S.of(context).ndefUnsavedChanges
        : _controller.decodeError == null && _controller.cardSerial != null
        ? S.of(context).ndefSynced
        : '';
    final button = FilledButton.icon(
      onPressed: _controller.canSave ? _save : null,
      icon: _saving && _controller.writing
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(LucideIcons.save, size: 18),
      label: Text(S.of(context).ndefSaveToKey),
    );

    if (mobile) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (status.isNotEmpty) ...[
            Text(
              status,
              style: Theme.of(context).textTheme.bodySmall!.copyWith(
                color: _controller.exceedsCapacity
                    ? Theme.of(context).colorScheme.error
                    : _muted,
              ),
            ),
            Spacing.height(10),
          ],
          button,
        ],
      );
    }
    return Row(
      children: [
        Flexible(
          child: Text(
            status,
            style: Theme.of(context).textTheme.bodyMedium!.copyWith(
              color: _controller.exceedsCapacity
                  ? Theme.of(context).colorScheme.error
                  : _muted,
            ),
          ),
        ),
        const SizedBox(width: 16),
        button,
      ],
    );
  }

  Widget _buildNotice(IconData icon, String text, Color color) {
    return Container(
      padding: Spacing.xy(16, 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: ConsoleStyle.control,
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          Spacing.width(12),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium!
                  .copyWith(color: _ink),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openEditor({int? index}) async {
    final record = await NdefRecordDialog.show(
      record: index == null ? null : _controller.records[index],
      defaultLanguage: Localizations.localeOf(context).languageCode,
    );
    if (record == null) return;
    if (index == null) {
      _controller.addRecord(record);
    } else {
      _controller.updateRecord(index, record);
    }
  }
}

enum _RecordAction { moveUp, moveDown, edit, delete }
