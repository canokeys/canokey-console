import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/models/piv.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_slot_list_item.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_slot_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  SlotInfo slot(int id) => SlotInfo(
    id,
    AlgorithmType.mldsa65,
    PinPolicy.once,
    TouchPolicy.always,
    Origin.generated,
    const [],
    false,
    0,
    0,
  );
  Widget app({
    double width = 600,
    Locale locale = const Locale('en'),
    Brightness brightness = Brightness.light,
    void Function(String, String, SlotInfo?)? onOpen,
    void Function(String)? onImport,
    void Function(String)? onExport,
    void Function(String)? onGenerate,
  }) => MaterialApp(
    locale: locale,
    theme: ThemeData(brightness: brightness),
    localizationsDelegates: const [
      S.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: S.delegate.supportedLocales,
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(
          width: width,
          child: PivSlotManager(
            slots: {0x9A: slot(0x9A), 0x9C: slot(0x9C), 0x82: slot(0x82)},
            retiredSlots: [for (var i = 0x82; i <= 0x95; i++) i],
            hasCertificate: (id) => {0x9A, 0x9D, 0x95}.contains(id),
            onOpenSlot: onOpen ?? (_, _, _) {},
            onImportSlot: onImport,
            onExportSlot: onExport,
            onGenerateSlot: onGenerate,
          ),
        ),
      ),
    ),
  );

  testWidgets(
    'desktop history expands, selects an empty slot and survives resize without reading it',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1500, 850);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      String? opened;
      await tester.pumpWidget(
        app(width: 1480, onOpen: (_, id, _) => opened = id),
      );
      await tester.pumpAndSettle();
      final s = S.current;
      await tester.tap(find.text(s.pivRetiredSlots));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(s.pivAllRetired));
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byIcon(Icons.chevron_right));
        await tester.pumpAndSettle();
      }
      final lastEmpty = find.text('94');
      await tester.ensureVisible(lastEmpty);
      await tester.pumpAndSettle();
      await tester.tap(lastEmpty);
      await tester.pumpAndSettle();
      expect(find.text(s.pivOpenSlot).hitTestable(), findsOneWidget);
      for (final width in [1040.0, 760.0, 1440.0]) {
        tester.view.physicalSize = Size(width, 850);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byType(PivSlotListItem),
          findsNWidgets(width < 880 ? 24 : 9),
        );
      }
      await tester.tap(find.text(s.pivRetiredSlots));
      await tester.pumpAndSettle();
      expect(find.byType(PivSlotListItem), findsNWidgets(4));
      expect(opened, isNull);
      await tester.tap(find.text(s.pivOpenSlot));
      expect(opened, '94');
    },
  );

  testWidgets('desktop slot actions target their own slot', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    String? imported, exported, generated, opened;
    await tester.pumpWidget(
      app(
        width: 1380,
        onImport: (slot) => imported = slot,
        onExport: (slot) => exported = slot,
        onGenerate: (slot) => generated = slot,
        onOpen: (_, slot, _) => opened = slot,
      ),
    );
    await tester.pumpAndSettle();
    Finder row(String slot) => find.byWidgetPredicate(
      (widget) => widget is PivSlotListItem && widget.slotNumber == slot,
    );
    Future<void> choose(String slot, String label) async {
      await tester.tap(
        find.descendant(
          of: row(slot),
          matching: find.byTooltip(S.current.actions),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(PopupMenuItem<VoidCallback>, label));
      await tester.pumpAndSettle();
    }

    await choose('9A', S.current.pivExportCertificate);
    expect(exported, '9A');
    await choose('9A', S.current.pivImportMaterial);
    expect(imported, '9A');
    await choose('9E', S.current.pivCreateCertificate);
    expect(generated, '9E');
    await tester.tap(row('9C'));
    await tester.pumpAndSettle();
    expect(opened, isNull);
    expect(tester.widget<PivSlotListItem>(row('9C')).selected, isTrue);
    expect(tester.widget<PivSlotListItem>(row('9A')).selected, isFalse);
    await tester.tap(find.text(S.current.pivOpenSlot));
    expect(opened, '9C');
    await choose('9A', S.current.pivOpenSlot);
    expect(opened, '9A');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'retired slots start collapsed, count keys and certificates, and open on tap',
    (tester) async {
      String? opened;
      await tester.pumpWidget(app(onOpen: (_, number, _) => opened = number));
      await tester.pumpAndSettle();
      expect(find.byType(PivSlotListItem), findsNWidgets(4));
      expect(find.text('2 occupied'), findsOneWidget);
      await tester.tap(find.text(S.current.pivRetiredSlots));
      await tester.pumpAndSettle();
      expect(find.byType(PivSlotListItem), findsNWidgets(6));
      await tester.ensureVisible(find.text(S.current.pivAllRetired));
      await tester.tap(find.text(S.current.pivAllRetired));
      await tester.pumpAndSettle();
      expect(find.byType(PivSlotListItem), findsNWidgets(24));
      await tester.ensureVisible(find.text('95'));
      await tester.tap(find.text('95'));
      expect(opened, '95');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Chinese dark narrow layout exposes all four distinct slot states',
    (tester) async {
      await tester.pumpWidget(
        app(
          width: 280,
          locale: const Locale('zh', 'Hans'),
          brightness: Brightness.dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(S.current.pivSlotKeyAndCertificate), findsOneWidget);
      expect(find.text(S.current.pivSlotKeyOnly), findsOneWidget);
      expect(find.text(S.current.pivSlotCertificateOnly), findsOneWidget);
      expect(find.text(S.current.pivEmpty), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
