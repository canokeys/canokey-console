import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:flutter/material.dart';

class PinAttempts extends StatelessWidget {
  const PinAttempts(
    this.remaining, {
    super.key,
    this.total,
    this.showTotal = false,
  });

  final int? remaining, total;
  final bool showTotal;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final color = switch (remaining) {
      0 => t.colorScheme.error,
      1 => t.colorScheme.attention,
      _ => t.colorScheme.onSurfaceVariant,
    };
    return Wrap(
      spacing: 6,
      runSpacing: 3,
      children: [
        Text(S.of(context).pivRetriesRemaining, style: t.textTheme.bodySmall),
        Text(
          showTotal
              ? '${remaining ?? '—'} / ${total ?? '—'}'
              : '${remaining ?? '—'}',
          style: t.textTheme.bodySmall!.copyWith(color: color),
        ),
      ],
    );
  }
}

class PinManagementList extends StatelessWidget {
  const PinManagementList(this.rows, {super.key});
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, row) in rows.indexed) ...[
        if (i > 0) const Divider(height: 6),
        row,
      ],
    ],
  );
}

class PinManagementRow extends StatelessWidget {
  const PinManagementRow({
    super.key,
    required this.title,
    this.detail,
    required this.action,
    required this.onPressed,
    this.blocked = false,
  });

  final String title;
  final Widget? detail;
  final String? action;
  final VoidCallback? onPressed;
  final bool blocked;

  static const _inset = EdgeInsets.symmetric(horizontal: 8);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 3,
      children: [
        Text(title, style: t.textTheme.bodyLarge),
        ?detail,
      ],
    );
    final control = blocked
        ? Container(
            alignment: AlignmentDirectional.centerStart,
            constraints: const BoxConstraints(
              minHeight: kMinInteractiveDimension,
            ),
            padding: _inset,
            child: Text(
              S.of(context).pivStatusBlocked,
              style: t.textTheme.labelLarge!.copyWith(
                color: t.colorScheme.error,
              ),
            ),
          )
        : action == null
        ? null
        : TextButton(
            onPressed: onPressed,
            style: TextButton.styleFrom(
              alignment: AlignmentDirectional.centerStart,
              padding: _inset,
              minimumSize: const Size(48, 40),
              tapTargetSize: MaterialTapTargetSize.padded,
              visualDensity: VisualDensity.standard,
              foregroundColor: t.colorScheme.link,
              textStyle: t.textTheme.labelLarge!.copyWith(
                fontWeight: FontWeight.w400,
              ),
            ),
            child: Text(action!),
          );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: LayoutBuilder(
        builder: (context, box) {
          if (control == null) return info;
          if (box.maxWidth <
              276 * MediaQuery.textScalerOf(context).scale(14) / 14) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [info, control],
            );
          }
          return Row(
            spacing: 8,
            children: [
              SizedBox(
                width: (box.maxWidth * .5).clamp(134.0, 212.0),
                child: info,
              ),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 240),
                  child: control,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
