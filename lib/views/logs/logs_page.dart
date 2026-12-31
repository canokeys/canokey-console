import 'package:canokey_console/controller/base/layout_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/logging.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/views/layout/layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LogsPage extends StatefulWidget {
  const LogsPage({super.key, this.store});

  final LogStore? store;

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  late final LogStore _store = widget.store ?? Logging.store;
  late final _text = _LogController(text: _store.text);
  final _scroll = ScrollController();
  final _layoutController = LayoutController();

  @override
  void initState() {
    super.initState();
    _store.addListener(_updated);
    _followLatest();
  }

  @override
  void dispose() {
    _store.removeListener(_updated);
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _updated() {
    final follow = !_scroll.hasClients || _scroll.position.extentAfter < 24;
    final text = _store.text;
    final selection = _text.selection;
    if (_text.text != text) {
      _text.value = TextEditingValue(
        text: text,
        selection: selection.isValid
            ? selection.copyWith(
                baseOffset: selection.baseOffset.clamp(0, text.length),
                extentOffset: selection.extentOffset.clamp(0, text.length),
              )
            : selection,
      );
    }
    setState(() {});
    if (follow && selection.isCollapsed) _followLatest();
  }

  void _followLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _more(bool clear) async {
    final s = S.of(context);
    // Snapshot before confirmation: never include events arriving behind it.
    final text = _text.text;
    final accepted = await AppDialog.show<bool>(
      AppConfirmationDialog(
        title: clear ? s.logsClear : s.logsFull,
        message: clear ? s.logsClearPrompt : s.logsFullPrompt,
        confirmLabel: clear ? s.logsClear : s.logsFull,
        destructive: true,
      ),
    );
    if (!mounted || accepted != true) return;
    if (clear) {
      _store.clear();
    } else {
      await _copy(text);
    }
  }

  Future<void> _copy(String text) async {
    final l10n = S.of(context);
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      Prompts.showPrompt(l10n.logsCopied, PromptType.success);
    } catch (_) {
      if (!mounted) return;
      Prompts.showPrompt(l10n.logsCopyFailed, PromptType.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = S.of(context);
    final mobile = ConsoleWidth.of(context) == ConsoleWidth.phone;
    return Layout(
      pageWidth: PageWidth.full,
      controller: _layoutController,
      title: l10n.logsTitle,
      scrollable: false,
      topActions: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _text,
        builder: (context, value, _) {
          final selected =
              value.selection.isValid && !value.selection.isCollapsed;
          final enabled = value.text.isNotEmpty;
          final label = selected ? l10n.logsSelection : l10n.logsSafe;
          final copy = !enabled
              ? null
              : () => _copy(
                  selected
                      ? value.selection.textInside(value.text)
                      : LogStore.redacted(value.text),
                );
          final icon = Icon(
            selected ? Icons.content_copy : Icons.privacy_tip_outlined,
            size: 20,
          );
          final room =
              !mobile && MediaQuery.textScalerOf(context).scale(14) <= 16;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Tooltip(
                message: label,
                child: room
                    ? OutlinedButton.icon(
                        onPressed: copy,
                        label: Text(label),
                        icon: icon,
                      )
                    : IconButton(
                        onPressed: copy,
                        icon: icon,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
              ),
              if (room) const SizedBox(width: 8),
              PopupMenuButton<bool>(
                enabled: enabled,
                onSelected: _more,
                itemBuilder: (_) => [
                  PopupMenuItem(value: false, child: Text(l10n.logsFull)),
                  PopupMenuItem(value: true, child: Text(l10n.logsClear)),
                ],
              ),
            ],
          );
        },
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      l10n.logsRecording,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    label: l10n.logsRecording,
                    child: Switch.adaptive(
                      activeTrackColor: Theme.of(context).colorScheme.primary,
                      activeThumbColor: Theme.of(context).colorScheme.onPrimary,
                      value: _store.enabled,
                      onChanged: _store.setEnabled,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TextField(
                controller: _text,
                scrollController: _scroll,
                readOnly: true,
                showCursor: false,
                expands: true,
                minLines: null,
                maxLines: null,
                textAlignVertical: TextAlignVertical.top,
                style: TextStyle(
                  fontFamily: ConsoleStyle.mono,
                  fontSize: 14,
                  height: 1.65,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                decoration: InputDecoration(
                  hintText: l10n.logsEmpty,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  filled: false,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  border: InputBorder.none,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keep every code unit in the original order for selection and redaction.
class _LogController extends TextEditingController {
  _LogController({required super.text});
  static final _prefix = RegExp(
    r'^(\d{4}-\d\d-\d\dT\S+ )(\[[A-Z]+\] )(\[[^\]\r\n]+\] )',
    multiLine: true,
  );

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final c = Theme.of(context).colorScheme;
    final spans = <TextSpan>[];
    var offset = 0;
    for (final m in _prefix.allMatches(text)) {
      final tone = switch (m[2]) {
        '[ERROR] ' || '[FATAL] ' => c.error,
        '[WARNING] ' => c.attention,
        '[INFO] ' => c.info,
        _ => c.muted,
      };
      spans.addAll([
        if (m.start > offset) TextSpan(text: text.substring(offset, m.start)),
        TextSpan(
          text: m[1],
          style: TextStyle(color: c.muted),
        ),
        TextSpan(
          text: m[2],
          style: TextStyle(color: tone),
        ),
        TextSpan(
          text: m[3],
          style: TextStyle(color: c.key),
        ),
      ]);
      offset = m.end;
    }
    spans.add(TextSpan(text: text.substring(offset)));
    return TextSpan(style: style, children: spans);
  }
}
