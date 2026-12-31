import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/models/piv.dart';
import 'package:canokey_console/models/piv_slot_review.dart';
import 'package:flutter/material.dart';

import 'piv_surface.dart';

class PivChangeSummary extends StatelessWidget {
  const PivChangeSummary({
    super.key,
    required this.review,
    required this.writesKey,
    required this.writesCert,
    this.algorithm,
    this.importing = false,
    required this.pinPolicy,
    required this.touchPolicy,
  });
  final PivSlotReview review;
  final bool writesKey, writesCert, importing;
  final AlgorithmType? algorithm;
  final PinPolicy? pinPolicy;
  final TouchPolicy? touchPolicy;

  bool get replacesKey => writesKey && (review.hasKey || review.keyUnknown);
  bool get replacesCert =>
      writesCert && (review.hasCertificate || review.stale);
  bool get destructive => replacesKey || replacesCert;
  String action(S s) {
    assert(destructive);
    if (replacesKey && replacesCert) return s.pivReplaceBoth;
    if (replacesKey) return s.pivReplaceKey;
    if (!writesKey) return s.pivReplaceCertificate;
    return importing ? s.pivImportReplace : s.pivCreateReplace;
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    String change(bool write, bool replace) => !write
        ? s.pivKeep
        : replace
        ? s.pivReplace
        : s.pivAdd;
    final key =
        review.algorithm?.label ??
        (review.keyUnknown ? s.pivStatusUnknown : s.pivEmpty);
    final subject = review.subject;
    final cert = review.hasCertificate
        ? (subject?.isNotEmpty == true ? subject! : s.pivCertificatePresent)
        : s.pivNoCertificate;
    final warnings = [
      if (writesKey && review.keyUnknown) s.pivUnknownKey,
      if (replacesKey) s.pivWriteKeyWarning,
      if (replacesCert) s.pivWriteCertWarning,
      if (writesKey && !writesCert && review.hasCertificate) s.pivKeepOldCert,
    ];
    return PivSurface(
      tinted: true,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(review.slot, style: PivStyle.text(context, 15, bold: true)),
          const SizedBox(height: 8),
          Text(
            '${s.pivPrivateKey}  ·  $key → ${change(writesKey, replacesKey)}${writesKey && algorithm != null ? "  ${algorithm!.label}" : ""}',
            style: PivStyle.text(context, 13),
          ),
          const SizedBox(height: 6),
          Text(
            '${s.pivCertificate}  ·  $cert → ${change(writesCert, replacesCert)}',
            style: PivStyle.text(context, 13),
          ),
          if (replacesCert && review.issuer != null) ...[
            const SizedBox(height: 5),
            Text(
              '${s.pivCertificateIssuer} · ${review.issuer}',
              style: PivStyle.text(context, 12, secondary: true),
            ),
            if (review.validTo != null)
              Text(
                '${s.pivCertificateValidTo} · ${review.validTo}',
                style: PivStyle.text(context, 12, secondary: true),
              ),
          ],
          if (pinPolicy != null) ...[
            const SizedBox(height: 8),
            Text(
              [
                s.pivPinPolicyChip(pinPolicy.toString()),
                if (touchPolicy != null)
                  s.pivTouchPolicyChip(touchPolicy.toString()),
              ].join(' · '),
              style: PivStyle.text(context, 12, secondary: true),
            ),
          ],
          for (final warning in warnings)
            Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Text(
                warning,
                style: PivStyle.text(
                  context,
                  13,
                ).copyWith(color: PivStyle.danger(context)),
              ),
            ),
        ],
      ),
    );
  }
}

class PivAlgorithmPicker extends StatelessWidget {
  const PivAlgorithmPicker({
    super.key,
    required this.value,
    required this.algorithms,
    required this.onChanged,
    this.limitHint,
  });
  final AlgorithmType value;
  final List<AlgorithmType> algorithms;
  final ValueChanged<AlgorithmType> onChanged;
  final String? limitHint;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    String group(AlgorithmType a) => a.isKeyAgreement
        ? s.pivAgreeGroup
        : a.isMlKem
        ? s.pivKemGroup
        : a.isMlDsa || a == AlgorithmType.ed448 || a == AlgorithmType.ed25519
        ? s.pivSigningGroup
        : s.pivGeneralGroup;
    final groups = <String, List<AlgorithmType>>{};
    for (final a in algorithms) {
      (groups[group(a)] ??= []).add(a);
    }
    final hint = value.isKeyAgreement
        ? s.pivAgreementHint
        : value.isMlKem
        ? s.pivKemHint
        : value == AlgorithmType.mldsa87
        ? s.pivSigningLimit
        : group(value) == s.pivSigningGroup
        ? s.pivSignHint
        : s.pivGeneralHint;
    final grouped = algorithms.length > 7;
    final choices = grouped
        ? groups.values.expand((x) => x).toList()
        : algorithms;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<AlgorithmType>(
          key: ValueKey(value),
          isExpanded: true,
          initialValue: value,
          dropdownColor: PivStyle.surface(context),
          borderRadius: ConsoleStyle.card,
          itemHeight: null,
          menuMaxHeight: MediaQuery.sizeOf(context).height * .72,
          decoration: InputDecoration(labelText: s.pivAlgorithm),
          selectedItemBuilder: (_) => [
            for (final a in choices)
              Align(alignment: Alignment.centerLeft, child: Text(a.label)),
          ],
          items: [
            for (final a in choices)
              DropdownMenuItem(
                value: a,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (grouped && groups[group(a)]!.first == a)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          group(a),
                          style: PivStyle.text(
                            context,
                            12,
                            bold: true,
                            secondary: true,
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(a.label),
                    ),
                  ],
                ),
              ),
          ],
          onChanged: (next) {
            if (next != null) onChanged(next);
          },
        ),
        const SizedBox(height: 8),
        Text(
          limitHint ?? hint,
          style: PivStyle.text(context, 13, secondary: true),
        ),
      ],
    );
  }
}

/// Mount only the active form. Each step starts at the top with its own
/// scroll position, even when the keyboard is visible on a small phone.
class PivFormSteps extends StatelessWidget {
  const PivFormSteps({
    super.key,
    required this.current,
    required this.title,
    required this.steps,
    required this.submit,
    required this.next,
    required this.back,
  });
  final int current;
  final List<Step> steps;
  final String title, submit;
  final Future<void> Function() next;
  final VoidCallback back;
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final step = steps[current];
    return SizedBox(
      width: 650,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppDialogHeader(title: title),
          LinearProgressIndicator(
            value: (current + 1) / steps.length,
            minHeight: 3,
            color: Theme.of(context).colorScheme.primary,
            backgroundColor: PivStyle.soft(context),
          ),
          Flexible(
            child: SingleChildScrollView(
              key: ValueKey(current),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        '${current + 1} / ${steps.length}',
                        style: PivStyle.text(context, 13, secondary: true),
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: step.title),
                    ],
                  ),
                  const SizedBox(height: 12),
                  step.content,
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                PivButton(
                  width: 104,
                  label: current == 0 ? s.cancel : s.back,
                  onPressed: back,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PivButton(
                    primary: true,
                    label: current == steps.length - 1 ? submit : s.next,
                    onPressed: next,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
