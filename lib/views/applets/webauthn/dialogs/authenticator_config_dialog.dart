import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/base_dialog.dart';
import 'package:canokey_console/helper/widgets/validators.dart';
import 'package:flutter/material.dart';

/// Device-global authenticatorConfig settings. The RP allowlist of
/// minPinLength (minPinLengthRPIDs) is deliberately not exposed.
class AuthenticatorConfigDialog extends BaseDialog {
  final bool? alwaysUv;
  final int? minPinLength;
  final Future<bool> Function() onToggleAlwaysUv;
  final Future<bool> Function(int newMinPinLength, bool forcePinChange)
  onSetMinPinLength;
  final Future<bool> Function() onEnableLongTouch;

  const AuthenticatorConfigDialog({
    super.key,
    required this.alwaysUv,
    required this.minPinLength,
    required this.onToggleAlwaysUv,
    required this.onSetMinPinLength,
    required this.onEnableLongTouch,
  });

  static Future<void> show({
    required bool? alwaysUv,
    required int? minPinLength,
    required Future<bool> Function() onToggleAlwaysUv,
    required Future<bool> Function(int newMinPinLength, bool forcePinChange)
    onSetMinPinLength,
    required Future<bool> Function() onEnableLongTouch,
  }) {
    return AppDialog.show(
      AuthenticatorConfigDialog(
        alwaysUv: alwaysUv,
        minPinLength: minPinLength,
        onToggleAlwaysUv: onToggleAlwaysUv,
        onSetMinPinLength: onSetMinPinLength,
        onEnableLongTouch: onEnableLongTouch,
      ),
    );
  }

  @override
  double get contentWidth => AppDialogWidth.medium;

  @override
  bool get managesOwnScrolling => true;

  @override
  State<AuthenticatorConfigDialog> createState() =>
      _AuthenticatorConfigDialogState();
}

class _AuthenticatorConfigDialogState
    extends BaseDialogState<AuthenticatorConfigDialog> {
  late bool _alwaysUv = widget.alwaysUv ?? false;
  late int _minimum = widget.minPinLength ?? 4;
  late final _length = TextEditingController(text: '$_minimum');
  String? _lengthError;
  bool _forceChange = false;
  bool _longTouchEnabled = false;

  @override
  void dispose() {
    _length.dispose();
    super.dispose();
  }

  Future<void> _toggleAlwaysUv() async {
    if (!await _confirm(S.of(context).webauthnAlwaysUvTogglePrompt)) return;
    if (!mounted) return;
    if (await widget.onToggleAlwaysUv() && mounted) {
      setState(() => _alwaysUv = !_alwaysUv);
    }
  }

  Future<void> _submitMinPinLength() async {
    final text = _length.text;
    final error = text.isEmpty
        ? S.of(context).oathRequired
        : IntValidator(
            min: _minimum < 4 ? 4 : _minimum,
            max: 63,
          ).validate(text, true, const {});
    if (error != null) {
      setState(() => _lengthError = error);
      return;
    }
    final next = int.parse(text);
    if (await widget.onSetMinPinLength(next, _forceChange) && mounted) {
      setState(() {
        _minimum = next;
        _forceChange = false;
      });
    }
  }

  Future<void> _enableLongTouch() async {
    final confirmed = await _confirm(
      S.of(context).webauthnLongTouchEnablePrompt,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    if (await widget.onEnableLongTouch() && mounted) {
      setState(() => _longTouchEnabled = true);
    }
  }

  Future<bool> _confirm(String message, {bool destructive = false}) async {
    return await AppDialog.show<bool>(
          AppConfirmationDialog(
            title: S.of(context).warning,
            message: message,
            confirmLabel: destructive
                ? S.of(context).enable
                : S.of(context).confirm,
            destructive: destructive,
          ),
        ) ??
        false;
  }

  Widget _settingRow(BuildContext context, Widget label, Widget control) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: LayoutBuilder(
          builder: (context, box) {
            final scaled = MediaQuery.textScalerOf(context).scale(16);
            if (box.maxWidth < 20 * scaled) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [label, control],
              );
            }
            return Row(
              spacing: 16,
              children: [
                Expanded(child: label),
                SizedBox(width: 84, child: control),
              ],
            );
          },
        ),
      );

  Widget _pinPolicy(BuildContext context, bool busy) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(s.webauthnMinPinLength, style: theme.textTheme.titleSmall),
        Semantics(
          liveRegion: _lengthError != null,
          child: Text(
            _lengthError ?? s.webauthnMinPinLengthHint(_minimum),
            style: theme.textTheme.bodyMedium!.copyWith(
              color: _lengthError == null
                  ? colors.onSurfaceVariant
                  : colors.error,
            ),
          ),
        ),
      ],
    );
    final field = Semantics(
      label: s.webauthnMinPinLength,
      child: TextField(
        enabled: !busy,
        onTap: SmartCard.eject,
        controller: _length,
        onChanged: (_) {
          if (_lengthError != null) setState(() => _lengthError = null);
        },
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        decoration: InputDecoration(
          isDense: true,
          enabledBorder: _lengthError == null
              ? null
              : theme.inputDecorationTheme.errorBorder,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _settingRow(context, label, field),
        const SizedBox(height: 4),
        AppDialogCheckbox(
          value: _forceChange,
          onChanged: (value) => setState(() => _forceChange = value!),
          title: Text(
            s.webauthnForcePinChange,
            style: theme.textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }

  Widget _longTouch(BuildContext context, bool busy) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final danger = theme.colorScheme.error;
    return _settingRow(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(s.webauthnLongTouchTitle, style: theme.textTheme.titleSmall),
          Text(
            s.webauthnLongTouchWarning,
            style: theme.textTheme.bodyMedium!.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      _longTouchEnabled
          ? Text(s.enabled, textAlign: TextAlign.center)
          : TextButton(
              style: TextButton.styleFrom(foregroundColor: danger),
              onPressed: busy
                  ? null
                  : () => AppDialogSurface.run(context, _enableLongTouch),
              child: Text(s.enable),
            ),
    );
  }

  @override
  Widget buildDialogContent() => Builder(
    builder: (context) {
      final s = S.of(context);
      final theme = Theme.of(context);
      final busy = AppDialogSurface.isBusy(context);
      return AppDialogLayout(
        header: AppDialogHeader(title: s.webauthnAuthenticatorSettings),
        body: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.alwaysUv != null)
                AppDialogSwitch(
                  value: _alwaysUv,
                  onChanged: (_) =>
                      AppDialogSurface.run(context, _toggleAlwaysUv),
                  title: Text(
                    s.webauthnAlwaysUv,
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    s.webauthnAlwaysUvDescription,
                    style: theme.textTheme.bodyMedium!.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (widget.minPinLength != null) ...[
                if (widget.alwaysUv != null)
                  const Divider(height: 28, indent: 12, endIndent: 12),
                _pinPolicy(context, busy),
              ],
              if (SmartCard.device.value?.touch != false) ...[
                const Divider(height: 28, indent: 12, endIndent: 12),
                _longTouch(context, busy),
              ],
            ],
          ),
        ),
        actions: [
          AppDialogAction(
            label: s.close,
            secondary: true,
            onPressed: () => Navigator.pop(context),
          ),
          if (widget.minPinLength != null)
            ValueListenableBuilder(
              valueListenable: _length,
              builder: (context, value, _) => AppDialogAction(
                label: s.webauthnSavePinPolicy,
                onPressed: _forceChange || int.tryParse(value.text) != _minimum
                    ? _submitMinPinLength
                    : null,
              ),
            ),
        ],
      );
    },
  );
}
