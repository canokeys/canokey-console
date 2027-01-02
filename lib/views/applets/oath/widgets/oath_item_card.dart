import 'dart:async';

import 'package:canokey_console/controller/applets/oath/oath_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/models/oath.dart';
import 'package:canokey_console/views/applets/oath/dialogs/delete_dialog.dart';
import 'package:canokey_console/views/applets/oath/dialogs/set_default_dialog.dart';
import 'package:canokey_console/views/layout/credential_list.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:timer_controller/timer_controller.dart';

enum _OathAction { delete, setDefault }

class OathItemCard extends StatelessWidget {
  final OathController controller;
  final String name;
  final OathItem item;

  const OathItemCard({
    super.key,
    required this.controller,
    required this.name,
    required this.item,
  });

  Widget _issuerIcon(BuildContext context, String label) {
    final brand = Theme.of(context).colorScheme.issuerMark(item.issuer);
    if (brand != null) {
      return Image.asset(
        'assets/images/oath/${brand.$1}.png',
        width: 32,
        height: 32,
        color: brand.$2,
        excludeFromSemantics: true,
      );
    }
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Container(
        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.primaryContainer,
          borderRadius: ConsoleStyle.control,
        ),
        child: Text(
          label.trim().isEmpty
              ? '?'
              : label.trim().characters.first.toUpperCase(),
          style: Theme.of(context).textTheme.titleSmall!
              .copyWith(color: colors.primary),
        ),
      ),
    );
  }

  String get _displayCode {
    if (item.code.isEmpty) return '••• •••';
    if (item.format == OathCodeFormat.decimal &&
        int.tryParse(item.code) != null &&
        (item.code.length == 6 || item.code.length == 8)) {
      final middle = item.code.length ~/ 2;
      return '${item.code.substring(0, middle)} ${item.code.substring(middle)}';
    }
    return item.code;
  }

  Widget _timer(BuildContext context, int remaining) {
    final t = Theme.of(context);
    final size = MediaQuery.textScalerOf(context).scale(13) * 2 + 4;
    final tone = remaining <= 5 ? t.colorScheme.attention : t.colorScheme.brand;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CircularProgressIndicator(
                value: (remaining / 30).clamp(0, 1),
                strokeWidth: 2,
                color: tone,
                backgroundColor: t.colorScheme.outlineVariant,
              ),
            ),
            Text(
              '$remaining',
              style: t.textTheme.bodySmall!.copyWith(
                color: remaining <= 5
                    ? t.colorScheme.attention
                    : t.colorScheme.onSurface,
                fontFamily: ConsoleStyle.mono,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _indicator(BuildContext context) {
    if (item.type == OathType.hotp ||
        (item.code.isEmpty && item.requireTouch)) {
      final pending = controller.isCalculating(name);
      final label = pending && item.requireTouch
          ? S.of(context).otpTouchPending
          : item.type == OathType.hotp
          ? S.of(context).otpNext
          : S.of(context).otpTouch;
      final c = Theme.of(context).colorScheme;
      final touch = item.type != OathType.hotp;
      return Tooltip(
        message: label,
        child: OutlinedButton.icon(
          label: Text(label),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(96, 40),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            disabledForegroundColor: pending
                ? (touch ? c.attention : c.link)
                : null,
            foregroundColor: touch ? c.attention : c.link,
            backgroundColor: touch ? c.attentionSoft : c.primaryContainer,
          ),
          onPressed: pending
              ? null
              : () async {
                  try {
                    await controller.calculate(name, item.type);
                  } catch (error, stack) {
                    controller.log.w(
                      'OATH calculation failed',
                      error: error,
                      stackTrace: stack,
                    );
                    Prompts.showPrompt(
                      S.current.operationFailed,
                      PromptType.danger,
                    );
                  }
                },
          icon: pending
              ? SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: touch ? c.attention : c.link,
                  ),
                )
              : Icon(
                  item.type == OathType.hotp
                      ? LucideIcons.refreshCw
                      : LucideIcons.hand,
                  size: 16,
                ),
        ),
      );
    }
    if (item.code.isEmpty) {
      return OutlinedButton.icon(
        onPressed: controller.refreshData,
        icon: const Icon(LucideIcons.refreshCw),
        label: Text(S.of(context).otpRead),
      );
    }
    return TimerControllerBuilder(
      controller: controller.timerController,
      builder: (context, value, child) => _timer(context, value.remaining),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final serial = controller.sourceSerial;
    final label = item.issuer.trim().isEmpty ? item.account : item.issuer;
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 18;
    final hasAccount = item.issuer.trim().isNotEmpty && item.account.isNotEmpty;
    final account = Text(
      item.account,
      style: t.bodyMedium!.copyWith(
        fontSize: 14,
        color: colors.onSurfaceVariant,
      ),
    );
    final identity = Row(
      children: [
        _issuerIcon(context, label),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: t.titleSmall),
              if (hasAccount && !largeText) ...[
                const SizedBox(height: 3),
                account,
              ],
            ],
          ),
        ),
      ],
    );
    final code = Text(
      _displayCode,
      style: ConsoleStyle.otp(t)
          .copyWith(color: item.code.isEmpty ? colors.muted : colors.onSurface),
    );
    final copy = _CopyCode(
      key: ValueKey((name, serial, item.code.isNotEmpty)),
      enabled: item.code.isNotEmpty,
      current: () => controller.copyableCode(item),
    );
    final more = PopupMenuButton<_OathAction>(
      tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
      position: PopupMenuPosition.under,
      icon: Icon(
        LucideIcons.moreHorizontal,
        size: 18,
        color: colors.onSurfaceVariant,
      ),
      onSelected: (action) {
        if (serial != controller.sourceSerial) {
          Prompts.showCardChanged();
          return;
        }
        switch (action) {
          case _OathAction.delete:
            DeleteDialog.show(
              name: name,
              onDelete: () => controller.delete(name),
            );
          case _OathAction.setDefault:
            SetDefaultDialog.show(
              name: name,
              onSetDefault: (slot, withEnter) =>
                  controller.setDefault(name, slot, withEnter),
            );
        }
      },
      itemBuilder: (context) => [
        if (controller.supportsKeyboard && item.type == OathType.hotp)
          PopupMenuItem(
            value: _OathAction.setDefault,
            child: Text(S.of(context).oathSetDefault),
          ),
        PopupMenuItem(
          value: _OathAction.delete,
          child: Row(
            children: [
              Icon(LucideIcons.trash2, size: 20, color: colors.error),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  S.of(context).delete,
                  style: TextStyle(color: colors.error),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final status = _indicator(context);
    return LayoutBuilder(
      builder: (context, box) {
        if (wideCredentials(context, box.maxWidth)) {
          return Container(
            padding: credentialInset,
            constraints: const BoxConstraints(minHeight: 60),
            child: OtpColumns(
              identity: Padding(
                padding: const EdgeInsets.fromLTRB(0, 10, 8, 10),
                child: identity,
              ),
              code: code,
              status: status,
              actions: Row(children: [copy, more]),
            ),
          );
        }
        final scale = MediaQuery.textScalerOf(context);
        // Reserve space for the widest grouped code, the status and the copy
        // target. Long action labels may wrap independently from the code.
        const inset = ConsoleStyle.rowInset;
        final statusWidth = box.maxWidth >= 400 ? 144.0 : 96.0;
        final indent = box.maxWidth >= 356 ? 44.0 : 0.0;
        final stacked =
            box.maxWidth - inset.horizontal <
                indent + scale.scale(24) * 5.5 + statusWidth + 48 ||
            scale.scale(24) > 28;
        return Padding(
          padding: inset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: identity),
                  more,
                ],
              ),
              if (hasAccount && largeText) account,
              if (stacked) ...[
                code,
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: status,
                      ),
                    ),
                    copy,
                  ],
                ),
              ] else
                Row(
                  children: [
                    SizedBox(width: indent),
                    Expanded(child: code),
                    SizedBox(
                      width: statusWidth,
                      child: Center(child: status),
                    ),
                    copy,
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

class OtpColumns extends StatelessWidget {
  const OtpColumns({
    super.key,
    required this.identity,
    required this.code,
    required this.status,
    required this.actions,
  });
  final Widget identity, code, status, actions;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: identity),
      SizedBox(
        width: 164,
        child: Align(alignment: Alignment.centerRight, child: code),
      ),
      const SizedBox(width: 12),
      SizedBox(width: 124, child: Center(child: status)),
      const SizedBox(width: 12),
      SizedBox(width: 96, child: Center(child: actions)),
    ],
  );
}

class _CopyCode extends StatefulWidget {
  const _CopyCode({super.key, required this.enabled, required this.current});
  final bool enabled;
  final String Function() current;
  @override
  State<_CopyCode> createState() => _CopyCodeState();
}

class _CopyCodeState extends State<_CopyCode> {
  Timer? _feedback;
  @override
  void dispose() {
    _feedback?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    final raw = widget.current();
    if (raw.isEmpty) return;
    await Prompts.copyText(
      raw,
      onCopied: () {
        if (!mounted) return;
        _feedback?.cancel();
        setState(() {
          _feedback = Timer(
            const Duration(milliseconds: 1400),
            () => setState(() => _feedback = null),
          );
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: S.of(context).copy,
    onPressed: widget.enabled ? _copy : null,
    icon: _feedback == null
        ? const Icon(LucideIcons.copy)
        : Semantics(
            liveRegion: true,
            label: S.of(context).copied,
            child: Icon(
              Icons.check_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
  );
}
