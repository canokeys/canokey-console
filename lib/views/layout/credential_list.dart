import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:flutter/material.dart';

bool wideCredentials(BuildContext context, double width) =>
    width >= 680 && MediaQuery.textScalerOf(context).scale(24) <= 28;

const credentialInset = EdgeInsets.symmetric(horizontal: 12);

class CredentialList extends StatelessWidget {
  const CredentialList({super.key, required this.rows});
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, row) in rows.indexed) ...[
        if (i > 0) const Divider(height: 7, indent: 12, endIndent: 12),
        _CredentialRow(key: row.key, child: row),
      ],
    ],
  );
}

// Hover highlights the record, but only its explicit controls are actionable.
class _CredentialRow extends StatefulWidget {
  const _CredentialRow({super.key, required this.child});
  final Widget child;
  @override
  State<_CredentialRow> createState() => _CredentialRowState();
}

class _CredentialRowState extends State<_CredentialRow> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: ConsoleStyle.motion(context, ConsoleStyle.feedback),
        decoration: BoxDecoration(
          color: _hover ? c.hover : c.canvas,
          borderRadius: ConsoleStyle.control,
        ),
        child: Material(type: MaterialType.transparency, child: widget.child),
      ),
    );
  }
}
