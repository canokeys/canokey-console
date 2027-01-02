import 'dart:async';

import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/logging.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

abstract final class AppDialog {
  static const Color barrierColor = Color(0x610b211b);

  static Future<T?> replace<T>(
    BuildContext currentDialogContext,
    Widget dialog, {
    bool useSafeArea = true,
  }) async {
    // Keep NFC polling suspended while the outgoing route finishes its reverse
    // transition. The replacement must not overlap that transition: otherwise
    // both dialog trees relayout during the keyboard animation.
    SmartCard.beginDialogInputScope();
    try {
      final route = ModalRoute.of(currentDialogContext);
      Navigator.of(currentDialogContext).pop();
      await route?.completed;
      return await show<T>(dialog, useSafeArea: useSafeArea);
    } finally {
      SmartCard.endDialogInputScope();
    }
  }

  static Future<T?> show<T>(Widget dialog, {bool useSafeArea = true}) async {
    final log = Logging.logger('Dialog');
    log.t('Open ${dialog.runtimeType}');
    SmartCard.beginDialogInputScope();
    var released = false;
    void releaseNfcScope() {
      if (released) {
        return;
      }
      released = true;
      SmartCard.endDialogInputScope();
    }

    try {
      return await Get.dialog<T>(
        _AppDialogNfcScope(onDispose: releaseNfcScope, child: dialog),
        barrierDismissible: false,
        barrierColor: barrierColor,
        transitionDuration: ConsoleStyle.motion(
          Get.context!,
          const Duration(milliseconds: 200),
        ),
        useSafeArea: useSafeArea,
      );
    } finally {
      releaseNfcScope();
      log.t('Close ${dialog.runtimeType}');
    }
  }
}

class _AppDialogNfcScope extends StatefulWidget {
  final Widget child;
  final VoidCallback onDispose;

  const _AppDialogNfcScope({required this.child, required this.onDispose});

  @override
  State<_AppDialogNfcScope> createState() => _AppDialogNfcScopeState();
}

class _AppDialogNfcScopeState extends State<_AppDialogNfcScope> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Shared operation scope for every dialog, including non-BaseDialog forms.
class AppDialogSurface extends StatefulWidget {
  final Widget child;
  final bool busy;
  const AppDialogSurface({super.key, required this.child, this.busy = false});

  static int _mountedScopes = 0;
  static bool get hasActiveDialog => _mountedScopes > 0;

  static bool isBusy(BuildContext context) =>
      _DialogOperationScope.isBusy(context);

  static Future<void> run(
    BuildContext context,
    FutureOr<void> Function() action,
  ) async {
    final scope = context.findAncestorStateOfType<_AppDialogSurfaceState>();
    if (scope == null) {
      await action();
    } else {
      await scope.run(action);
    }
  }

  @override
  State<AppDialogSurface> createState() => _AppDialogSurfaceState();
}

class _AppDialogSurfaceState extends State<AppDialogSurface> {
  bool busy = false;
  bool get isBusy => busy || widget.busy;

  @override
  void initState() {
    super.initState();
    AppDialogSurface._mountedScopes++;
  }

  @override
  void dispose() {
    AppDialogSurface._mountedScopes--;
    super.dispose();
  }

  Future<void> run(FutureOr<void> Function() action) async {
    if (isBusy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => busy = true);
    try {
      await action();
    } on CardChangedError {
      Prompts.showCardChanged();
    } on UserCanceledError {
      // Cancellation is not a failure.
    } catch (error, stack) {
      Logging.logger('Dialog')
          .e('Dialog operation failed', error: error, stackTrace: stack);
      Prompts.showPrompt(S.current.operationFailed, PromptType.danger);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !isBusy,
    child: Dialog(
      clipBehavior: Clip.antiAlias,
      insetAnimationDuration: Duration.zero,
      child: _DialogOperationScope(
        busy: isBusy,
        child: Stack(
          children: [
            AbsorbPointer(absorbing: isBusy, child: widget.child),
            if (isBusy && (ModalRoute.of(context)?.isCurrent ?? true))
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: LinearProgressIndicator(minHeight: 3),
              ),
          ],
        ),
      ),
    ),
  );
}

class _DialogOperationScope extends InheritedWidget {
  final bool busy;
  const _DialogOperationScope({required this.busy, required super.child});
  static bool isBusy(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_DialogOperationScope>()
          ?.busy ??
      false;
  @override
  bool updateShouldNotify(_DialogOperationScope oldWidget) =>
      busy != oldWidget.busy;
}

/// Fixed header and actions, with only the body scrolling on small screens.
class AppDialogLayout extends StatelessWidget {
  final Widget header;
  final Widget body;
  final List<Widget> actions;
  const AppDialogLayout({
    super.key,
    required this.header,
    required this.body,
    required this.actions,
  });
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      header,
      Flexible(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: body,
        ),
      ),
      AppDialogActions(children: actions),
    ],
  );
}

/// Declarative variant used by existing forms that provide chrome as children.
class AppDialogColumn extends StatelessWidget {
  final List<Widget> children;
  final MainAxisSize mainAxisSize;
  final CrossAxisAlignment crossAxisAlignment;
  const AppDialogColumn({
    super.key,
    required this.children,
    this.mainAxisSize = MainAxisSize.min,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });
  @override
  Widget build(BuildContext context) {
    final header = children.first;
    final footer = children.last;
    assert(header is AppDialogHeader && footer is AppDialogActions);
    final body = children.sublist(1, children.length - 1);

    return AppDialogLayout(
      header: header,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: crossAxisAlignment,
        children: body,
      ),
      actions: (footer as AppDialogActions).children,
    );
  }
}

class AppConfirmationDialog extends StatelessWidget {
  final String title, message, confirmLabel;
  final String? cancelLabel;
  final bool destructive;
  const AppConfirmationDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.cancelLabel,
    this.destructive = false,
  });
  @override
  Widget build(BuildContext context) => AppDialogSurface(
    child: SizedBox(
      width: AppDialogWidth.compact,
      child: AppDialogLayout(
        header: AppDialogHeader(title: title),
        body: Padding(padding: const EdgeInsets.all(24), child: Text(message)),
        actions: [
          AppDialogAction(
            label: cancelLabel ?? S.of(context).cancel,
            secondary: true,
            onPressed: () => Navigator.pop(context, false),
          ),
          AppDialogAction(
            label: confirmLabel,
            destructive: destructive,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    ),
  );
}

abstract final class AppDialogWidth {
  static const double compact = 424;
  static const double medium = 520;
  static const double large = 640;
}

/// Shared dialog chrome, also used by forms with their own scrolling.
class AppDialogHeader extends StatelessWidget {
  const AppDialogHeader({
    super.key,
    required this.title,
    this.icon,
    this.description,
    this.showClose = true,
    this.onClose,
    this.closeEnabled = true,
  });

  final String title;
  final bool showClose;

  /// Defaults to a bare [Navigator.pop]. Dialogs that must run cleanup on
  /// dismissal (completing a [Completer], invoking `onCancel`, ...) MUST pass
  /// an explicit [onClose], otherwise closing via the X button skips it.
  final VoidCallback? onClose;
  final bool closeEnabled;
  final IconData? icon;
  final String? description;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 20, 16, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                color: Theme.of(context).colorScheme.primary,
                size: 20,
              ),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            if (showClose)
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed:
                    closeEnabled && !_DialogOperationScope.isBusy(context)
                    ? (onClose ?? () => Navigator.of(context).pop())
                    : null,
                icon: const Icon(Icons.close, size: 22),
              ),
          ],
        ),
        if (description != null) ...[
          const SizedBox(height: 12),
          Text(
            description!,
            style: TextStyle(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    ),
  );
}

class AppDialogActions extends StatelessWidget {
  const AppDialogActions({super.key, required this.children});
  bool get isDestructive =>
      children.whereType<AppDialogAction>().any((action) => action.destructive);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
    child: SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.end,
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: children,
      ),
    ),
  );
}

class AppDialogAction extends StatelessWidget {
  const AppDialogAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.autofocus = false,
    this.secondary = false,
    this.destructive = false,
  });
  final String label;
  final FutureOr<void> Function()? onPressed;
  final bool secondary, destructive, autofocus;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FilledButton(
      autofocus:
          !destructive &&
          (autofocus ||
              (secondary &&
                  (context
                          .findAncestorWidgetOfExactType<AppDialogActions>()
                          ?.isDestructive ??
                      false))),
      onPressed: onPressed == null || _DialogOperationScope.isBusy(context)
          ? null
          : () => AppDialogSurface.run(context, onPressed!),
      style: FilledButton.styleFrom(
        backgroundColor: secondary
            ? colors.secondaryContainer
            : destructive
            ? colors.error
            : null,
        foregroundColor: secondary
            ? colors.onSecondaryContainer
            : destructive
            ? colors.onError
            : null,
        minimumSize: const Size(84, 40),
      ),
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}

class AppDialogChoice extends StatelessWidget {
  const AppDialogChoice({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.horizontalPadding = 24,
  });
  final String title;
  final String? subtitle;
  final double horizontalPadding;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = colors.link;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 4),
      child: Semantics(
        checked: selected,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: selected ? colors.primaryContainer : colors.surface,
          borderRadius: ConsoleStyle.control,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: selected ? accent : colors.onSurfaceVariant,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 16,
                            color: selected ? accent : colors.onSurface,
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One interaction target for the checkbox, its label and the row's whitespace.
class AppDialogCheckbox extends StatelessWidget {
  const AppDialogCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    required this.title,
    this.subtitle,
  });
  final bool value;
  final ValueChanged<bool?>? onChanged;
  final Widget title;
  final Widget? subtitle;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    borderRadius: ConsoleStyle.control,
    clipBehavior: Clip.antiAlias,
    child: ListTileTheme(
      data: const ListTileThemeData(minTileHeight: 48, horizontalTitleGap: 12),
      child: CheckboxListTile(
        value: value,
        onChanged: _DialogOperationScope.isBusy(context) ? null : onChanged,
        title: title,
        subtitle: subtitle,
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        visualDensity: VisualDensity.standard,
        materialTapTargetSize: MaterialTapTargetSize.padded,
        dense: false,
        activeColor: Theme.of(context).colorScheme.primary,
        shape: RoundedRectangleBorder(borderRadius: ConsoleStyle.control),
      ),
    ),
  );
}

/// Immediate settings use switches; the full row shares the switch's action.
class AppDialogSwitch extends StatelessWidget {
  const AppDialogSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.title,
    this.subtitle,
  });
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget title;
  final Widget? subtitle;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    borderRadius: ConsoleStyle.control,
    clipBehavior: Clip.antiAlias,
    child: SwitchListTile(
      value: value,
      onChanged: _DialogOperationScope.isBusy(context) ? null : onChanged,
      title: title,
      subtitle: subtitle,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      controlAffinity: ListTileControlAffinity.trailing,
      activeThumbColor: Theme.of(context).colorScheme.onPrimary,
      activeTrackColor: Theme.of(context).colorScheme.primary,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      dense: false,
      shape: RoundedRectangleBorder(borderRadius: ConsoleStyle.control),
    ),
  );
}

class SecretVisibilityButton extends StatelessWidget {
  const SecretVisibilityButton({
    super.key,
    required this.visible,
    required this.onPressed,
  });
  final bool visible;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: visible ? S.of(context).hideSecret : S.of(context).revealSecret,
    icon: Icon(
      visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
    ),
    onPressed: onPressed,
  );
}
