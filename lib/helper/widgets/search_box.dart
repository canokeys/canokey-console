import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SearchBox extends StatefulWidget {
  const SearchBox({super.key, this.query, this.hintText});

  final RxString? query;
  final String? hintText;

  @override
  State<SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<SearchBox> {
  late final _text = TextEditingController(text: widget.query?.value);
  Worker? _changes;
  final FocusNode _focusNode = FocusNode();
  static const _findShortcuts = [
    SingleActivator(LogicalKeyboardKey.keyF, control: true),
    SingleActivator(LogicalKeyboardKey.keyF, meta: true),
  ];

  @override
  void initState() {
    super.initState();
    final query = widget.query;
    if (query != null) {
      _changes = ever(query, (String value) {
        if (value == _text.text) return;
        _text.value = TextEditingValue(
          text: value,
          selection: TextSelection.collapsed(offset: value.length),
        );
        if (value.isEmpty) _focusNode.requestFocus();
      });
    }
    FocusManager.instance.addEarlyKeyEventHandler(_handleFindShortcut);
  }

  KeyEventResult _handleFindShortcut(KeyEvent event) {
    if (ModalRoute.of(context)?.isCurrent == false ||
        !_focusNode.canRequestFocus ||
        !_findShortcuts.any(
          (shortcut) => shortcut.accepts(event, HardwareKeyboard.instance),
        )) {
      return KeyEventResult.ignored;
    }

    // Handle find before the focused text field or browser consumes it.
    _focusNode.requestFocus();
    SmartCard.eject();
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_handleFindShortcut);
    _changes?.dispose();
    _text.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: _text,
      focusNode: _focusNode,
      style: Theme.of(context).textTheme.bodyMedium,
      onChanged: (value) => widget.query?.value = value,
      onTap: SmartCard.eject,
      onTapOutside: (_) => _focusNode.unfocus(),
      decoration: InputDecoration(
        hintText: widget.hintText ?? S.of(context).search,
        hintMaxLines: 3,
        prefixIcon: const Icon(LucideIcons.search, size: 18),
        prefixIconConstraints: const BoxConstraints(minWidth: 42),
        isDense: true,
        contentPadding: EdgeInsets.symmetric(
          vertical: MediaQuery.sizeOf(context).width < 768 ? 14 : 10,
          horizontal: 12,
        ),
      ),
    );
  }
}
