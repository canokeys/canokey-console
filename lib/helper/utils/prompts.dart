import 'dart:async';

import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

enum PromptType { success, info, warning, danger }

enum CardReadPhase { waiting, reading }

class Prompts {
  /// Shared by page reads, BaseDialog forms and custom dialogs.
  static final cardReadPhase = ValueNotifier<CardReadPhase?>(null);
  static OverlayEntry? _pollingEntry;
  static OverlayState? _pollingOverlay;
  static OverlayEntry? _resultEntry;
  static OverlayState? _resultOverlay;

  static Future<void> copyText(String value, {VoidCallback? onCopied}) async {
    try {
      await Clipboard.setData(ClipboardData(text: value));
    } catch (_) {
      showPrompt(S.current.operationFailed, PromptType.danger);
      return;
    }
    if (onCopied != null) {
      onCopied();
    } else {
      showPrompt(S.current.copied, PromptType.success);
    }
  }

  static String getPinFailureResult(String resp) {
    resp = resp.toUpperCase();
    if (resp == '6983') {
      return S.of(Get.context!).appletLocked;
    } else if (resp == '6982') {
      return S.of(Get.context!).pinIncorrect;
    } else if (resp.startsWith('63C')) {
      String retries = resp[resp.length - 1];
      return S.of(Get.context!).pinRetries(retries);
    } else if (resp == '6700') {
      return S.of(Get.context!).pinLength;
    } else if (isStorageFull(resp)) {
      return S.of(Get.context!).storageFull;
    } else {
      return S.current.operationFailed;
    }
  }

  static void promptPinFailureResult(String resp) =>
      showPrompt(getPinFailureResult(resp), PromptType.danger);

  static bool isStorageFull(String resp) {
    final sw = resp.toUpperCase();
    return sw == '6A84' || sw == '6581';
  }

  static void showCardChanged() =>
      showPrompt(S.current.useOriginalCard, PromptType.warning);

  static void showPrompt(String content, PromptType type) {
    stopPromptAndroidPolling();
    // Use the navigator overlay on every platform so results remain visible
    // above modal barriers. Validation errors stay next to their form fields.
    dismissTransientPrompt();
    final overlay = Get.key.currentState!.overlay!;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) {
        final c = Theme.of(context).colorScheme;
        final (background, foreground, icon) = switch (type) {
          PromptType.success => (
            c.primaryContainer,
            c.link,
            Icons.check_circle_outline,
          ),
          PromptType.warning => (
            c.attentionSoft,
            c.attention,
            Icons.warning_amber_rounded,
          ),
          PromptType.danger => (
            c.errorContainer,
            c.onErrorContainer,
            Icons.error_outline,
          ),
          PromptType.info => (c.infoSoft, c.info, Icons.info_outline),
        };
        return _ResultNotice(
          message: content,
          failure: type == PromptType.danger,
          color: background,
          foreground: foreground,
          icon: icon,
          duration: Duration(seconds: type == PromptType.success ? 3 : 6),
          onClose: () {
            if (identical(_resultEntry, entry)) dismissTransientPrompt();
          },
        );
      },
    );
    _resultEntry = entry;
    _resultOverlay = overlay;
    overlay.insert(entry);
  }

  static void dismissTransientPrompt() {
    if (_resultOverlay?.mounted == true) {
      _resultEntry?.remove();
      _resultEntry?.dispose();
    }
    _resultEntry = null;
    _resultOverlay = null;
  }

  static void promptAndroidPolling() {
    dismissTransientPrompt();
    _dismissAndroidPollingNotice();
    _showCardReadNotice(CardReadPhase.waiting);
  }

  static void promptAndroidReading() =>
      _showCardReadNotice(CardReadPhase.reading);

  static void _showCardReadNotice(CardReadPhase phase) {
    cardReadPhase.value = phase;
    if (_pollingEntry != null) return;
    final overlay = Get.key.currentState?.overlay;
    if (overlay == null) return;
    final entry = OverlayEntry(builder: (_) => const _PollingNotice());
    _pollingEntry = entry;
    _pollingOverlay = overlay;
    overlay.insert(entry);
  }

  static void stopPromptAndroidPolling() {
    cardReadPhase.value = null;
    _dismissAndroidPollingNotice();
  }

  static void _dismissAndroidPollingNotice() {
    if (_pollingOverlay?.mounted == true) {
      _pollingEntry?.remove();
      _pollingEntry?.dispose();
    }
    _pollingEntry = null;
    _pollingOverlay = null;
  }
}

class UserCanceledError {}

class _PollingNotice extends StatelessWidget {
  const _PollingNotice();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<CardReadPhase?>(
    valueListenable: Prompts.cardReadPhase,
    builder: (context, phase, _) => phase == null
        ? const SizedBox.shrink()
        : Positioned(
            left: 16,
            right: 16,
            bottom: 16 + MediaQuery.viewInsetsOf(context).bottom,
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Semantics(
                    liveRegion: true,
                    child: Material(
                      color: phase == CardReadPhase.waiting
                          ? Theme.of(context).colorScheme.attentionSoft
                          : Theme.of(context).colorScheme.infoSoft,
                      textStyle: Theme.of(context).textTheme.bodyMedium!
                          .copyWith(
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                      elevation: 3,
                      borderRadius: ConsoleStyle.card,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            SizedBox.square(
                              dimension: 32,
                              child: phase == CardReadPhase.waiting
                                  ? Icon(
                                      Icons.contactless_outlined,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .attention,
                                      size: 32,
                                    )
                                  : const Padding(
                                      padding: EdgeInsets.all(4),
                                      child: CircularProgressIndicator(
                                        strokeWidth: 3,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    phase == CardReadPhase.waiting
                                        ? S.of(context).androidAlertTitle
                                        : S.of(context).nfcReadingTitle,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall,
                                  ),
                                  Text(
                                    phase == CardReadPhase.waiting
                                        ? S.of(context).nfcWaitingMessage
                                        : S.of(context).readingAlertMessage,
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
              ),
            ),
          ),
  );
}

/// The timer belongs to the overlay widget, so app/route teardown cancels it.
class _ResultNotice extends StatefulWidget {
  final String message;
  final bool failure;
  final Color color, foreground;
  final IconData icon;
  final Duration duration;
  final VoidCallback onClose;
  const _ResultNotice({
    required this.message,
    required this.failure,
    required this.color,
    required this.foreground,
    required this.icon,
    required this.duration,
    required this.onClose,
  });
  @override
  State<_ResultNotice> createState() => _ResultNoticeState();
}

class _ResultNoticeState extends State<_ResultNotice> {
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer(widget.duration, widget.onClose);
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Leave the bottom action row available for recovery on small screens.
    final top = widget.failure && MediaQuery.sizeOf(context).width < 768;
    return Positioned(
      left: 16,
      right: 16,
      top: top ? 12 : null,
      bottom: top ? null : 16 + MediaQuery.viewInsetsOf(context).bottom,
      child: SafeArea(
        top: top,
        bottom: !top,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Semantics(
              liveRegion: true,
              child: Material(
                color: widget.color,
                elevation: 3,
                borderRadius: ConsoleStyle.card,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
                  child: Row(
                    children: [
                      Icon(widget.icon, color: widget.foreground),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight:
                                ((MediaQuery.sizeOf(context).height -
                                            MediaQuery.viewInsetsOf(context)
                                                .bottom) *
                                        .4)
                                    .clamp(48.0, 240.0),
                          ),
                          child: SingleChildScrollView(
                            child: Text(
                              widget.message,
                              style: Theme.of(context).textTheme.bodyMedium!
                                  .copyWith(color: widget.foreground),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: MaterialLocalizations.of(context)
                            .closeButtonTooltip,
                        onPressed: widget.onClose,
                        icon: Icon(Icons.close, color: widget.foreground),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
