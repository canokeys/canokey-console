import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:canokey_console/models/openpgp.dart';
import 'package:canokey_console/views/applets/settings/widgets/info_item.dart';
import 'package:flutter/material.dart';

class OpenPgpTouchPolicyCard extends StatelessWidget {
  final OpenPgpCardInfo info;
  final void Function(OpenPgpKeySlotInfo slot) onChange;
  final VoidCallback onChangeCacheTime;

  const OpenPgpTouchPolicyCard({
    super.key,
    required this.info,
    required this.onChange,
    required this.onChangeCacheTime,
  });

  @override
  Widget build(BuildContext context) {
    return AppletSectionCard(
      title: S.of(context).openpgpUIF,
      child: Column(
        children: [
          for (final type in OpenPgpKeyType.values) ...[
            _policyRow(context, info.keySlots[type]!),
            const Divider(height: 7, indent: 12, endIndent: 12),
          ],
          _row(
            context,

            title: S.of(context).openpgpUifCacheTime,
            value: _cacheTimeLabel(context),
            onTap: onChangeCacheTime,
            enabled: info.touchCacheTime != null,
          ),
        ],
      ),
    );
  }

  Widget _policyRow(BuildContext context, OpenPgpKeySlotInfo slot) {
    return _row(
      context,

      title: slot.type.label,
      value: _touchPolicyLabel(context, slot.touchPolicy),
      onTap: () => onChange(slot),
      enabled:
          !slot.touchFixed &&
          OpenPgpTouchPolicy.writableValues.contains(slot.touchPolicy),
    );
  }

  Widget _row(
    BuildContext context, {

    required String title,
    required String value,
    required VoidCallback onTap,
    required bool enabled,
  }) {
    return InfoItem(
      title: title,
      value: value,
      copyable: false,
      onTap: enabled ? onTap : null,
    );
  }

  String _cacheTimeLabel(BuildContext context) {
    final seconds = info.touchCacheTime;
    if (seconds == null) {
      return S.of(context).notSupported;
    }
    if (seconds == 0) {
      return S.of(context).openpgpTouchCacheOff;
    }
    return S.of(context).openpgpTouchCacheSeconds(seconds);
  }

  String _touchPolicyLabel(BuildContext context, OpenPgpTouchPolicy policy) {
    switch (policy) {
      case OpenPgpTouchPolicy.off:
        return S.of(context).openpgpTouchNone;
      case OpenPgpTouchPolicy.on:
        return S.of(context).openpgpTouchRequired;
      case OpenPgpTouchPolicy.permanent:
        return S.of(context).openpgpTouchPermanent;
      case OpenPgpTouchPolicy.cached:
        return S.of(context).openpgpTouchCached;
      case OpenPgpTouchPolicy.cachedPermanent:
        return S.of(context).openpgpTouchPermanentCached;
    }
  }
}
