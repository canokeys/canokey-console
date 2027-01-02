import 'dart:convert';
import 'dart:typed_data';

import 'package:canokey_console/controller/applets/ndef/ndef_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/app_theme.dart';
import 'package:canokey_console/helper/theme/theme_customizer.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/models/ndef.dart';
import 'package:canokey_console/views/applets/ndef/ndef_page.dart';
import 'package:canokey_console/views/layout/left_bar.dart';
import 'package:canokey_console/views/layout/top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ndef/ndef.dart';

void main() {
  setUp(() {
    Get.testMode = true;
  });

  tearDown(() {
    Get.reset();
  });

  testWidgets('NFC editor stays centered as the sidebar and window resize', (
    tester,
  ) async {
    _setTestSize(tester, const Size(2048, 1200));
    final prefs = ThemeCustomizer.instance;
    final condensed = prefs.leftBarCondensed;
    addTearDown(() => prefs.leftBarCondensed = condensed);
    prefs.leftBarCondensed = false;
    final controller = _TestNdefController();
    Get.put<NdefController>(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    Rect header() {
      final bar = tester.getRect(find.byType(TopBar));
      final sidebar = tester.getRect(find.byType(LeftBar));
      expect(
        bar.left - sidebar.right,
        closeTo(tester.view.physicalSize.width - bar.right, 1),
      );
      return bar;
    }

    final prompt = header();
    controller.polled = true;
    controller.addRecord(NdefDocument.textRecord('Draft', language: 'en'));
    await tester.pumpAndSettle();

    Rect editor() {
      final bar = header();
      final capacity = tester.getRect(find.byType(LinearProgressIndicator));
      final footer = tester.getRect(find.text(S.current.ndefUnsavedChanges));
      expect(capacity.left, bar.left);
      expect(capacity.right, bar.right);
      expect(footer.left, bar.left);
      return bar;
    }

    final expanded = editor();
    expect(expanded.width, greaterThan(prompt.width));
    await tester.tap(find.byIcon(LucideIcons.panelLeft));
    await tester.pumpAndSettle();
    final collapsed = editor();
    expect(collapsed.left, lessThan(expanded.left));
    expect(collapsed.width, expanded.width);
    await tester.tap(find.byIcon(LucideIcons.panelLeft));
    tester.view.physicalSize = const Size(1024, 768);
    await tester.pumpAndSettle();
    expect(editor().width, lessThan(expanded.width));
    await _disposePage(tester);
  });

  for (final mobile in [true, false]) {
    testWidgets(
      'dirty tag keeps a reachable save action and guards navigation (mobile $mobile)',
      (tester) async {
        _setTestSize(
          tester,
          mobile ? const Size(390, 844) : const Size(1440, 960),
        );
        final controller = _configuredController();
        Get.put<NdefController>(controller);
        await tester.pumpWidget(_app());
        await tester.pumpAndSettle();
        controller.addRecord(
          NdefDocument.uriRecord('https://draft.example.org'),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(S.current.ndefSaveToKey).hitTestable(),
          findsOneWidget,
        );
        expect(
          find.text(S.current.ndefAddRecord).hitTestable(),
          findsOneWidget,
        );
        if (mobile) {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          await tester.tap(find.text(S.current.keepEditing));
          await tester.pumpAndSettle();
          expect(controller.dirty, isTrue);
          tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('OTP').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text(S.current.keepEditing));
        await tester.pumpAndSettle();
        expect(controller.dirty, isTrue);
        expect(controller.records, hasLength(4));
        await tester.tap(find.text('OTP').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text(S.current.discardChanges));
        await tester.pumpAndSettle();
        expect(Get.currentRoute, '/applets/oath');
        await _disposePage(tester);
      },
    );
  }

  testWidgets('disabled NFC Tag centers the iPhone refresh action', (
    tester,
  ) async {
    const size = Size(390, 844);
    _setTestSize(tester, size);
    final controller = _TestNdefController()
      ..disabledMessage = 'NFC Tag is disabled';
    Get.put<NdefController>(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    final refresh = find.ancestor(
      of: find.text(S.current.refresh),
      matching: find.bySubtype<ButtonStyleButton>(),
    );
    final bounds = tester.getRect(refresh);
    expect(bounds.center.dx, closeTo(size.width / 2, 1));
    expect(bounds.height, greaterThanOrEqualTo(48));
    await tester.tap(refresh);
    await tester.pumpAndSettle();
    expect(controller.refreshCount, 1);
    await _disposePage(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('opens NFC Tag read-only settings from the iPhone toolbar', (
    tester,
  ) async {
    _setTestSize(tester, const Size(390, 844));
    final controller = _TestNdefController();
    Get.put<NdefController>(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    final setting = find.byTooltip(S.current.settingsNDEFReadonly);
    expect(setting, findsNothing);
    controller.polled = true;
    controller.update();
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: find.byType(TopBar), matching: setting),
      findsOneWidget,
    );
    expect(find.text(S.current.settingsNDEFReadonly), findsNothing);
    await tester.tap(setting);
    await tester.pumpAndSettle();
    final checkbox = find.byType(AppDialogCheckbox);
    expect(tester.widget<AppDialogCheckbox>(checkbox).value, isFalse);
    await tester.tap(checkbox);
    await tester.tap(find.text(S.current.save));
    await tester.pumpAndSettle();

    expect(controller.readOnlyChanges, [(true, '01020304')]);
    expect(find.text(S.current.ndefReadOnlyStatus), findsOneWidget);
    expect(_button(tester, S.current.ndefAddRecord).onPressed, isNull);
    await _disposePage(tester);
    await tester.pump();
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('empty and read-only states retain safe edit and save controls', (
    tester,
  ) async {
    _setTestSize(tester, const Size(1536, 1000));
    final controller = _TestNdefController()..polled = true;
    Get.put<NdefController>(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text(S.current.ndefNoRecords), findsOneWidget);
    expect(find.text(S.current.ndefWritable), findsOneWidget);
    expect(_button(tester, S.current.ndefAddRecord).onPressed, isNotNull);
    expect(_button(tester, S.current.ndefSaveToKey).onPressed, isNull);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0,
    );
    controller.addRecord(NdefDocument.textRecord('Hello', language: 'en'));
    await tester.pumpAndSettle();
    expect(_button(tester, S.current.ndefSaveToKey).onPressed, isNotNull);
    controller.readOnly = true;
    controller.update();
    await tester.pumpAndSettle();
    expect(find.text(S.current.ndefReadOnlyStatus), findsOneWidget);
    expect(find.text(S.current.ndefReadOnlyDescription), findsOneWidget);
    expect(_button(tester, S.current.ndefAddRecord).onPressed, isNull);
    expect(_button(tester, S.current.ndefSaveToKey).onPressed, isNull);
    expect(tester.takeException(), isNull);
    await _disposePage(tester);
  });

  testWidgets('capacity and decoding failures disable saving', (tester) async {
    _setTestSize(tester, const Size(1280, 1000));
    final controller = _configuredController()
      ..dirty = true
      ..maxMessageLength = 1;
    Get.put<NdefController>(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text(S.current.ndefCapacityExceeded), findsOneWidget);
    expect(_button(tester, S.current.ndefSaveToKey).onPressed, isNull);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      1,
    );
    controller.maxMessageLength = 1022;
    controller.decodeError = S.current.ndefInvalidMessage;
    controller.update();
    await tester.pumpAndSettle();
    expect(find.text(S.current.ndefInvalidMessage), findsOneWidget);
    expect(_button(tester, S.current.ndefAddRecord).onPressed, isNull);
    expect(_button(tester, S.current.ndefSaveToKey).onPressed, isNull);
    expect(tester.takeException(), isNull);
    await _disposePage(tester);
  });

  testWidgets(
    'overview and records fit narrow screens with large text in both themes',
    (tester) async {
      _setTestSize(tester, const Size(320, 1000));
      final controller = _TestNdefController()..polled = true;
      Get.put<NdefController>(controller);
      for (final dark in [false, true]) {
        await tester.pumpWidget(_app(dark: dark, scale: 2));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        controller.records = [
          NdefDocument.textRecord('Long record ' * 30, language: 'en'),
        ];
        controller.readOnly = true;
        controller.update();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text(S.current.ndefSaveToKey));
        expect(tester.takeException(), isNull);
        controller.records = [];
        controller.readOnly = false;
        controller.update();
      }
      await _disposePage(tester);
    },
  );

  testWidgets('renders configured records at desktop width', (tester) async {
    _setTestSize(tester, const Size(1280, 800));
    Get.put<NdefController>(_configuredController());
    await tester.pumpWidget(_app());
    await tester.pump();

    expect(find.text('NFC tag content'), findsOneWidget);
    expect(find.text('https://canokeys.org'), findsOneWidget);
    expect(find.text('Hello'), findsOneWidget);
    expect(find.text('application/example'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _disposePage(tester);
  });

  testWidgets('renders compact record actions at mobile width', (tester) async {
    _setTestSize(tester, const Size(390, 844));
    Get.put<NdefController>(_configuredController());
    await tester.pumpWidget(_app());
    await tester.pump();

    expect(find.byIcon(LucideIcons.moreHorizontal), findsNWidgets(3));
    expect(find.text('Save to CanoKey'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _disposePage(tester);
  });
}

void _setTestSize(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

Future<void> _disposePage(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await Get.delete<NdefController>(force: true);
}

NdefController _configuredController() {
  return _TestNdefController()
    ..polled = true
    ..records = [
      NdefDocument.uriRecord('https://canokeys.org'),
      NdefDocument.textRecord('Hello', language: 'en'),
      NDEFRecord(
        tnf: TypeNameFormat.media,
        type: Uint8List.fromList(utf8.encode('application/example')),
        payload: Uint8List.fromList([1, 2, 3]),
      ),
    ];
}

class _TestNdefController extends NdefController {
  final readOnlyChanges = <(bool, String)>[];
  int refreshCount = 0;

  @override
  Future<void> refreshData() async {
    refreshCount++;
  }

  @override
  String get cardSerial => '01020304';

  @override
  void onReady() {}

  @override
  Future<bool> changeReadOnly(
    bool value, {
    required String expectedSerial,
  }) async {
    readOnlyChanges.add((value, expectedSerial));
    readOnly = value;
    update();
    return true;
  }
}

FilledButton _button(WidgetTester tester, String label) =>
    tester.widget<FilledButton>(
      find.ancestor(of: find.text(label), matching: find.byType(FilledButton)),
    );

Widget _app({bool dark = false, double scale = 1}) {
  return GetMaterialApp(
    locale: const Locale('en'),
    theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    localizationsDelegates: const [
      S.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: S.delegate.supportedLocales,
    getPages: [GetPage(name: '/applets/oath', page: () => const Scaffold())],
    home: const NdefPage(),
  );
}
