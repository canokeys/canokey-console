import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/base_dialog.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:flutter/material.dart';

class AppletSwitchesDialog extends BaseDialog {
  @override
  double get contentWidth => AppDialogWidth.medium;
  final CanoKey canokey;
  final Future<void> Function(Map<Func, bool> values) onConfirm;

  const AppletSwitchesDialog({
    super.key,
    required this.canokey,
    required this.onConfirm,
  });

  static Future<void> show({
    required CanoKey canokey,
    required Future<void> Function(Map<Func, bool> values) onConfirm,
  }) {
    return AppDialog.show(
      AppletSwitchesDialog(canokey: canokey, onConfirm: onConfirm),
    );
  }

  @override
  bool get managesOwnScrolling => true;

  @override
  State<AppletSwitchesDialog> createState() => _AppletSwitchesDialogState();
}

class _AppletSwitchesDialogState extends BaseDialogState<AppletSwitchesDialog> {
  late final Map<Func, bool> _initialValues;
  late final Map<Func, bool> _values;

  @override
  void initState() {
    super.initState();
    final supported = widget.canokey.getFunctionSet();
    _initialValues = {
      Func.passSwitch: widget.canokey.passEnabled,
      Func.webAuthnSwitch: widget.canokey.webAuthnEnabled,
      Func.ndefEnabled: widget.canokey.ndefEnabled,
      Func.pivCcIdSwitch: widget.canokey.pivCcIdEnabled,
      Func.pivNfcSwitch: widget.canokey.pivNfcEnabled,
      Func.openPgpCcIdSwitch: widget.canokey.openPgpCcIdEnabled,
      Func.openPgpNfcSwitch: widget.canokey.openPgpNfcEnabled,
    }..removeWhere((func, _) => !supported.contains(func));
    _values = Map.of(_initialValues);
  }

  String get _disabled => [
    for (final entry in _values.entries)
      if (_initialValues[entry.key] == true && !entry.value)
        switch (entry.key) {
          Func.passSwitch => 'Pass',
          Func.webAuthnSwitch => 'WebAuthn',
          Func.ndefEnabled => 'NFC Tag',
          Func.pivCcIdSwitch => 'PIV USB',
          Func.pivNfcSwitch => 'PIV NFC',
          Func.openPgpCcIdSwitch => 'OpenPGP USB',
          Func.openPgpNfcSwitch => 'OpenPGP NFC',
          _ => entry.key.name,
        },
  ].join(', ');

  @override
  Widget buildDialogContent() {
    return AppDialogColumn(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppDialogHeader(
          title: S.of(context).settingsAppletSwitches,
          icon: Icons.settings_outlined,
          description: _disabled.isEmpty
              ? S.of(context).settingsAppletSwitchesDescription
              : S.of(context).disableInterfaces(_disabled),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _row('Pass', switches: {Func.passSwitch: S.of(context).enable}),
              _row(
                'WebAuthn',
                switches: {Func.webAuthnSwitch: S.of(context).enable},
              ),
              _row(
                'NFC Tag',
                switches: {Func.ndefEnabled: S.of(context).enable},
              ),
              _row(
                'PIV',
                switches: {Func.pivCcIdSwitch: 'USB', Func.pivNfcSwitch: 'NFC'},
              ),
              _row(
                'OpenPGP',
                switches: {
                  Func.openPgpCcIdSwitch: 'USB',
                  Func.openPgpNfcSwitch: 'NFC',
                },
              ),
            ],
          ),
        ),
        AppDialogActions(
          children: [
            AppDialogAction(
              label: S.of(context).cancel,
              onPressed: () => Navigator.pop(context),
              secondary: true,
              destructive: false,
            ),
            AppDialogAction(
              label: S.of(context).save,
              onPressed: _submit,
              secondary: false,
              destructive: false,
            ),
          ],
        ),
      ],
    );
  }

  Widget _row(String title, {required Map<Func, String> switches}) {
    final availableSwitches = switches.entries
        .where((entry) => _values.containsKey(entry.key))
        .toList(growable: false);

    if (availableSwitches.isEmpty) return const SizedBox.shrink();
    final icon = switch (title) {
      'Pass' => Icons.keyboard_outlined,
      'WebAuthn' => Icons.key_outlined,
      'NFC Tag' => Icons.nfc,
      'PIV' => Icons.credit_card,
      _ => Icons.lock_outline,
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant
                .withValues(alpha: .5),
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final label = Row(
            children: [
              Icon(icon, size: 24),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          );
          final controls = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final entry in availableSwitches)
                _switchControl(entry.key, entry.value),
            ],
          );
          if (constraints.maxWidth < 330 ||
              MediaQuery.textScalerOf(context).scale(14) > 20) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [label, const SizedBox(height: 8), controls],
            );
          }
          return Row(
            children: [
              Expanded(child: label),
              Expanded(child: controls),
            ],
          );
        },
      ),
    );
  }

  Widget _switchControl(Func func, String label) {
    return AppDialogCheckbox(
      value: _values[func]!,
      onChanged: (value) => setState(() => _values[func] = value ?? false),
      title: Text(label, style: Theme.of(context).textTheme.bodySmall),
    );
  }

  Future<void> _submit() async {
    final changed = <Func, bool>{};
    for (final entry in _values.entries) {
      if (_initialValues[entry.key] != entry.value) {
        changed[entry.key] = entry.value;
      }
    }
    await widget.onConfirm(changed);
  }
}
