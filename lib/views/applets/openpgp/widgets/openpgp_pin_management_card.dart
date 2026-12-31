import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:canokey_console/models/openpgp.dart';
import 'package:flutter/material.dart';

class OpenPgpPinManagementCard extends StatelessWidget {
  final OpenPgpPinState pinState;
  final VoidCallback onChangeUserPin;
  final VoidCallback onChangeAdminPin;
  final VoidCallback onUnblockPin;
  final VoidCallback onSetResetCode;
  final VoidCallback onSetPinRetries;
  final VoidCallback onSetSignaturePinPolicy;
  final bool supportsPinRetryConfig;

  const OpenPgpPinManagementCard({
    super.key,
    required this.pinState,
    required this.onChangeUserPin,
    required this.onChangeAdminPin,
    required this.onUnblockPin,
    required this.onSetResetCode,
    required this.onSetPinRetries,
    required this.onSetSignaturePinPolicy,
    required this.supportsPinRetryConfig,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final adminEnabled = pinState.adminRetries != 0;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final t = Theme.of(context);
    Widget entry(String title, String detail, Widget action) {
      final info = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 3,
        children: [
          Text(title, style: t.textTheme.bodyLarge),
          Text(
            detail,
            style: t.textTheme.bodyMedium!.copyWith(
              fontSize: 14,
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      );
      return Padding(
        padding: ConsoleStyle.rowInset,
        child: LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth < 400 * scale) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [info, action],
              );
            }
            return Row(
              spacing: 12,
              children: [
                SizedBox(
                  width: (box.maxWidth * .53).clamp(172.0, 280.0),
                  child: info,
                ),
                Flexible(
                  child: SizedBox(width: 204 * scale, child: action),
                ),
              ],
            );
          },
        ),
      );
    }

    return AppletSectionCard(
      title: s.pivPinManagement,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_locked) ...[
            Text(
              s.pgpUserLocked,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.error),
            ),
            if (!_recoverable) Text(s.pgpNoRecovery),
            const SizedBox(height: 8),
          ],
          entry(
            s.openpgpUserPin,
            _retryValue(context, pinState.userRetries),
            _locked
                ? _button(
                    context,
                    s.openpgpUnblockUserPin,
                    onUnblockPin,
                    enabled: _recoverable,
                    primary: _recoverable,
                  )
                : _button(context, s.changePin, onChangeUserPin),
          ),
          const Divider(height: 5, indent: 12, endIndent: 12),
          entry(
            s.openpgpAdminPin,
            _retryValue(context, pinState.adminRetries),
            _button(
              context,
              s.openpgpChangeAdminPin,
              onChangeAdminPin,
              enabled: adminEnabled,
            ),
          ),
          const Divider(height: 5, indent: 12, endIndent: 12),
          entry(
            s.openpgpResetCode,
            _retryValue(context, pinState.resetRetries),
            _button(
              context,
              s.openpgpSetResetCode,
              onSetResetCode,
              enabled: adminEnabled,
            ),
          ),
          const Divider(height: 5, indent: 12, endIndent: 12),
          entry(
            s.openpgpSignaturePin,
            pinState.signaturePinForced
                ? s.openpgpVerifyEverySignature
                : s.openpgpVerifyOnceAfterInsertion,
            _button(
              context,
              s.openpgpSignaturePinPolicy,
              onSetSignaturePinPolicy,
              enabled: adminEnabled,
            ),
          ),
          if (supportsPinRetryConfig) ...[
            const Divider(height: 5, indent: 12, endIndent: 12),
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 4),
              child: _button(
                context,
                s.openpgpSetPinRetries,
                onSetPinRetries,
                enabled: adminEnabled,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _retryValue(BuildContext context, int? remaining) {
    if (remaining == null) {
      return S.of(context).openpgpRetriesUnknown;
    }
    return S.of(context).openpgpRetries(remaining);
  }

  bool get _locked => pinState.userRetries == 0;
  bool get _recoverable =>
      pinState.adminRetries != 0 || pinState.resetRetries != 0;
  Widget _button(
    BuildContext context,
    String text,
    VoidCallback onTap, {
    bool enabled = true,
    bool primary = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    return TextButton(
      onPressed: enabled ? onTap : null,
      style: TextButton.styleFrom(
        alignment: Alignment.centerLeft,
        backgroundColor: primary ? colors.primary : null,
        foregroundColor: primary ? colors.onPrimary : null,
      ),
      child: Text(text),
    );
  }
}
