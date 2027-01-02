import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:canokey_console/models/piv.dart';
import 'package:canokey_console/src/rust/api/crypto.dart' show X509CertData;
import 'package:canokey_console/views/applets/piv/widgets/piv_slot_list_item.dart';
import 'package:flutter/material.dart';

class PivSlotManager extends StatefulWidget {
  const PivSlotManager({
    super.key,
    required this.slots,
    required this.retiredSlots,
    required this.hasCertificate,
    required this.onOpenSlot,
    this.certificateAlgorithms = const {},
    this.certificates = const {},
    this.keyMetadataSupported = true,
    this.supportsTouch = true,
    this.credentialSettings,
    this.onImportSlot,
    this.onExportSlot,
    this.onGenerateSlot,
  });
  final Widget? credentialSettings;
  final void Function(String)? onImportSlot, onExportSlot, onGenerateSlot;
  final Map<int, SlotInfo> slots;
  final Map<int, String> certificateAlgorithms;
  final Map<int, X509CertData> certificates;
  final bool keyMetadataSupported, supportsTouch;
  final List<int> retiredSlots;
  final bool Function(int) hasCertificate;
  final void Function(String, String, SlotInfo?) onOpenSlot;

  @override
  State<PivSlotManager> createState() => _PivSlotManagerState();
}

class _PivSlotManagerState extends State<PivSlotManager> {
  bool _expanded = false, _showAll = false;
  final _detailKey = GlobalKey();
  int _historyPage = 0;
  int _selected = 0x9a;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context);
    final names = <int, String>{
      0x9a: s.pivAuthentication,
      0x9c: s.pivSignature,
      0x9d: s.pivKeyManagement,
      0x9e: s.pivCardAuthentication,
      for (final id in widget.retiredSlots) id: s.pivRetiredSlot(id - 0x81),
    };
    final selected = names.containsKey(_selected) ? _selected : 0x9a;
    final occupied = widget.retiredSlots
        .where(
          (id) => widget.slots.containsKey(id) || widget.hasCertificate(id),
        )
        .toList();
    return LayoutBuilder(
      builder: (context, box) {
        final split =
            box.maxWidth >= 880 &&
            MediaQuery.textScalerOf(context).scale(14) <= 18;
        PivSlotListItem row(int id) {
          final number = id.toRadixString(16).toUpperCase();
          final slot = widget.slots[id];
          final algorithm = slot?.algorithm;
          return PivSlotListItem(
            title: names[id]!,
            slotNumber: number,
            slot: slot,
            selected: split && selected == id,
            onSelect: split
                ? () {
                    setState(() => _selected = id);
                    if (widget.retiredSlots.contains(id)) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        final target = _detailKey.currentContext;
                        if (target != null) {
                          Scrollable.ensureVisible(
                            target,
                            alignmentPolicy: ScrollPositionAlignmentPolicy
                                .keepVisibleAtStart,
                            duration: ConsoleStyle.motion(
                              target,
                              const Duration(milliseconds: 180),
                            ),
                          );
                        }
                      });
                    }
                  }
                : null,
            hasCertificate: widget.hasCertificate(id),
            certificateAlgorithm: widget.certificateAlgorithms[id],
            keyMetadataSupported: widget.keyMetadataSupported,
            onTap: () => widget.onOpenSlot(names[id]!, number, slot),
            onImport: widget.onImportSlot == null
                ? null
                : () => widget.onImportSlot!(number),
            onExport: widget.onExportSlot == null
                ? null
                : () => widget.onExportSlot!(number),
            onGenerate:
                widget.onGenerateSlot == null ||
                    algorithm == AlgorithmType.unknown ||
                    (algorithm?.isKeyAgreement ?? false) ||
                    (algorithm?.isMlKem ?? false)
                ? null
                : () => widget.onGenerateSlot!(number),
          );
        }

        final wide = split && box.maxWidth >= 1360;
        final col = slotColumnWidth(box.maxWidth);
        final showAll = _showAll || !widget.keyMetadataSupported;
        // A long directory must not push management below twenty empty rows.
        final history = showAll ? widget.retiredSlots : occupied;
        const pageSize = 5;
        final paged = split && history.length > pageSize;
        final page = paged
            ? _historyPage.clamp(0, (history.length - 1) ~/ pageSize)
            : 0;
        final visible = paged
            ? history.skip(page * pageSize).take(pageSize)
            : history;
        final local = MaterialLocalizations.of(context);
        // Keep one scroll owner. Expansion and scroll position must never
        // share a PageStorage entry (bool versus double).
        final list = AppletSectionCard(
          title: s.pivSlotShortcut,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final id in names.keys.take(4)) row(id),
              if (widget.retiredSlots.isNotEmpty) ...[
                const Divider(height: 16, indent: 12, endIndent: 12),
                Semantics(
                  expanded: _expanded,
                  button: true,
                  child: InkWell(
                    borderRadius: ConsoleStyle.control,
                    onTap: () => setState(() => _expanded = !_expanded),
                    child: Padding(
                      padding: ConsoleStyle.rowInset,
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.pivRetiredSlots,
                                  style: t.textTheme.titleSmall,
                                ),
                                if (widget.keyMetadataSupported) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    s.pivOccupiedSlots(occupied.length),
                                    style: t.textTheme.bodySmall,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Icon(
                            _expanded ? Icons.expand_less : Icons.expand_more,
                            color: t.colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_expanded) ...[
                  if (!showAll && occupied.isEmpty)
                    Padding(
                      padding: ConsoleStyle.rowInset,
                      child: Text(
                        s.pivNoRetired,
                        style: t.textTheme.bodyMedium,
                      ),
                    ),
                  if (paged)
                    Row(
                      children: [
                        IconButton(
                          tooltip: local.previousPageTooltip,
                          icon: const Icon(Icons.chevron_left),
                          onPressed: page == 0
                              ? null
                              : () => setState(() => _historyPage = page - 1),
                        ),
                        Expanded(
                          child: Text(
                            local.pageRowsInfoTitle(
                              page * pageSize + 1,
                              page * pageSize + visible.length,
                              history.length,
                              false,
                            ),
                            textAlign: TextAlign.center,
                            style: t.textTheme.bodySmall,
                          ),
                        ),
                        IconButton(
                          tooltip: local.nextPageTooltip,
                          icon: const Icon(Icons.chevron_right),
                          onPressed: (page + 1) * pageSize >= history.length
                              ? null
                              : () => setState(() => _historyPage = page + 1),
                        ),
                      ],
                    ),
                  for (final id in visible) row(id),
                  if (!showAll && occupied.length < widget.retiredSlots.length)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() {
                          _showAll = true;
                          final index = widget.retiredSlots.indexOf(selected);
                          _historyPage = index < 0 ? 0 : index ~/ pageSize;
                        }),
                        child: Text(s.pivAllRetired),
                      ),
                    ),
                ],
              ],
            ],
          ),
        );
        final settings = widget.credentialSettings;
        final summary = _SlotSummary(
          item: row(selected),
          certificate: widget.certificates[selected],
          supportsTouch: widget.supportsTouch,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: ConsoleStyle.section,
          children: [
            if (!split)
              list
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: slotGutter,
                children: [
                  SizedBox(width: col, child: list),
                  Expanded(
                    child: KeyedSubtree(key: _detailKey, child: summary),
                  ),
                  if (wide && settings != null)
                    SizedBox(
                      width: (box.maxWidth * .225).clamp(312.0, 360.0),
                      child: settings,
                    ),
                ],
              ),
            if (!wide && settings != null) settings,
          ],
        );
      },
    );
  }
}

const slotGutter = 28.0;
double slotColumnWidth(double width) => (width * .285).clamp(280.0, 340.0);

/// This is a view of the current directory only. Loading any further metadata
/// is reserved for the existing explicit slot actions.
class _SlotSummary extends StatelessWidget {
  const _SlotSummary({
    required this.item,
    required this.certificate,
    required this.supportsTouch,
  });
  final PivSlotListItem item;
  final X509CertData? certificate;
  final bool supportsTouch;
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final t = Theme.of(context);
    final cert = certificate;
    final slot = item.slot;
    final status = pivSlotStatus(
      s,
      slot,
      item.hasCertificate,
      item.keyMetadataSupported,
    );
    Widget field(String label, String value, {bool technical = false}) {
      final key = Text(
        label,
        style: t.textTheme.bodyMedium!.copyWith(
          color: t.colorScheme.onSurfaceVariant,
        ),
      );
      final data = SelectableText(
        value,
        style: technical
            ? t.textTheme.bodyMedium!.copyWith(
                fontFamily: ConsoleStyle.mono,
                fontSize: 14,
              )
            : t.textTheme.bodyLarge,
      );
      return LayoutBuilder(
        builder: (context, box) {
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          if (box.maxWidth < 410 * scale ||
              value.length > 48 && box.maxWidth < 540 * scale) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [key, data],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              SizedBox(width: 112 * scale, child: key),
              Expanded(child: data),
            ],
          );
        },
      );
    }

    return AppletPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                item.slotNumber,
                style: t.textTheme.titleLarge!.copyWith(
                  fontFamily: ConsoleStyle.mono,
                  color: t.colorScheme.certificate,
                ),
              ),
              Text(
                pivSlotDisplayName(item.title),
                style: t.textTheme.titleLarge,
              ),
              Text(
                status,
                style: t.textTheme.bodyMedium!.copyWith(
                  color: t.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (slot != null) ...[
            field(s.pivAlgorithm, slot.algorithmLabel, technical: true),
            field(
              s.pivOrigin,
              slot.origin == Origin.generated
                  ? s.pivOriginGenerated
                  : s.pivOriginImported,
            ),
            field(
              s.pivPinPolicy,
              PivSlotPolicies.pinPolicyLabel(context, slot.pinPolicy),
            ),
            if (supportsTouch)
              field(
                s.pivTouchPolicy,
                PivSlotPolicies.touchPolicyLabel(context, slot.touchPolicy),
              ),
          ] else if (!item.keyMetadataSupported && item.hasCertificate)
            field(s.pivPrivateKey, s.pivStatusUnknown),
          if (item.hasCertificate) ...[
            const Divider(height: 8),
            field(
              s.pivCertificate,
              item.certificateAlgorithm ?? s.pivCertificatePresent,
              technical: item.certificateAlgorithm != null,
            ),
            if (cert == null)
              Text(s.pivCertificatePending, style: t.textTheme.bodySmall)
            else
              for (final (label, value) in [
                (s.pivCertificateSubject, cert.subject),
                (s.pivCertificateIssuer, cert.issuer),
                (s.pivCertificateValidFrom, cert.notBefore),
                (s.pivCertificateValidTo, cert.notAfter),
              ])
                if (value.isNotEmpty) field(label, value, technical: true),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (!item.hasCertificate &&
                  slot == null &&
                  item.keyMetadataSupported &&
                  item.onGenerate != null)
                OutlinedButton(
                  onPressed: item.onGenerate,
                  child: Text(s.pivCreateCertificate),
                ),
              if (item.hasCertificate && item.onExport != null)
                OutlinedButton(
                  onPressed: item.onExport,
                  child: Text(s.pivExportCertificate),
                )
              else if (item.onImport != null)
                TextButton(
                  onPressed: item.onImport,
                  child: Text(s.pivImportMaterial),
                ),
              TextButton(onPressed: item.onTap, child: Text(s.pivOpenSlot)),
            ],
          ),
        ],
      ),
    );
  }
}
