import 'dart:async';

import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/storage/local_storage.dart';
import 'package:canokey_console/helper/theme/app_theme.dart';
import 'package:canokey_console/helper/utils/screenshot_mode.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:canokey_console/views/applets/settings/dialogs/applet_switches_dialog.dart';
import 'package:canokey_console/views/applets/settings/dialogs/language_dialog.dart';
import 'package:canokey_console/views/applets/settings/dialogs/reset_dialog.dart';
import 'package:canokey_console/views/applets/settings/dialogs/switch_dialog.dart';
import 'package:canokey_console/views/applets/settings/dialogs/theme_mode_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    Get.testMode = true;
    SharedPreferences.setMockInitialValues({});
    await LocalStorage.init();
  });
  tearDown(Get.reset);

  testWidgets(
    'Enter cancels factory reset and a pending confirmation runs only once',
    (tester) async {
      final pending = Completer<void>();
      var calls = 0;
      await tester.pumpWidget(
        _app(
          ResetDialog(
            onReset: () {
              calls++;
              return pending.future;
            },
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text(S.current.settingsResetAllPrompt), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(ResetDialog), findsNothing);
      expect(calls, 0);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final confirm = find.text(S.current.settingsResetConfirm);
      await tester.tap(confirm);
      await tester.tap(confirm);
      await tester.pump();
      expect(calls, 1);
      for (final button in tester.widgetList<FilledButton>(
        find.byType(FilledButton),
      )) {
        expect(button.onPressed, isNull);
      }
      pending.complete();
      await tester.pumpAndSettle();
      Get.back();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'large text keeps applet reset scoped and cancellation reachable',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 480);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var calls = 0;
      await S.load(const Locale('zh', 'Hans'));
      await tester.pumpWidget(
        _app(
          ResetDialog(
            applet: Applet.piv,
            action: S.current.settingsResetPIV,
            onReset: () async {
              calls++;
            },
          ),
          dark: true,
          scale: 2,
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text(S.current.settingsResetApplet('PIV')), findsOneWidget);
      expect(find.text(S.current.settingsResetConfirm), findsNothing);
      final action = find.text(S.current.settingsResetPIV).last;
      await tester.ensureVisible(action);
      expect(action.hitTestable(), findsOneWidget);
      final cancel = find.text(S.current.cancel);
      await tester.ensureVisible(cancel);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(find.byType(ResetDialog), findsNothing);
      expect(calls, 0);
    },
  );

  testWidgets(
    'settings dialogs fit desktop, phone and large text in both themes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final card = ScreenshotMode.canoKey();
      for (final (size, dark, scale) in [
        (const Size(1100, 900), false, 1.0),
        (const Size(390, 844), true, 1.0),
        (const Size(320, 640), false, 2.0),
      ]) {
        tester.view.physicalSize = size;
        for (final dialog in <Widget>[
          const LanguageDialog(),
          const ThemeModeDialog(),
          AppletSwitchesDialog(canokey: card, onConfirm: (_) async {}),
          SwitchDialog(title: 'NFC', initialValue: true, onConfirm: (_) {}),
        ]) {
          await tester.pumpWidget(_app(dialog, dark: dark, scale: scale));
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(AppDialogHeader), findsOneWidget);
          await tester.ensureVisible(find.text(S.current.save));
          await tester.pumpAndSettle();
          expect(find.text(S.current.save).hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
          Get.back();
          await tester.pumpAndSettle();
          await tester.pumpWidget(const SizedBox.shrink());
        }
      }
    },
  );

  testWidgets('applet selection is staged until confirmation', (tester) async {
    final card = ScreenshotMode.canoKey();
    Map<Func, bool>? submitted;
    await tester.pumpWidget(
      _app(
        AppletSwitchesDialog(
          canokey: card,
          onConfirm: (values) async {
            submitted = values;
          },
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    expect(
      tester.widget<Checkbox>(find.byType(Checkbox).first).value,
      !card.passEnabled,
    );
    expect(submitted, isNull);
    await tester.ensureVisible(find.text(S.current.save));
    await tester.tap(find.text(S.current.save));
    await tester.pump();
    expect(submitted, {Func.passSwitch: !card.passEnabled});
    Get.back();
    await tester.pumpAndSettle();
  });

  testWidgets('each applet switch updates and can be toggled back', (
    tester,
  ) async {
    final card = ScreenshotMode.canoKey();
    Map<Func, bool>? submitted;
    await tester.pumpWidget(
      _app(
        AppletSwitchesDialog(
          canokey: card,
          onConfirm: (values) async => submitted = values,
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final checkboxes = find.byType(Checkbox);
    expect(checkboxes, findsNWidgets(7));
    for (var index = 0; index < 7; index++) {
      final checkbox = checkboxes.at(index);
      final initial = tester.widget<Checkbox>(checkbox).value;
      await tester.ensureVisible(checkbox);
      await tester.tap(checkbox);
      await tester.pumpAndSettle();
      expect(tester.widget<Checkbox>(checkbox).value, !initial!);
      await tester.tap(checkbox);
      await tester.pumpAndSettle();
      expect(tester.widget<Checkbox>(checkbox).value, initial);
    }

    expect(submitted, isNull);
    await tester.ensureVisible(find.text(S.current.save));
    await tester.tap(find.text(S.current.save));
    await tester.pumpAndSettle();
    expect(submitted, isEmpty);
    Get.back();
    await tester.pumpAndSettle();
  });
}

Widget _app(Widget dialog, {bool dark = false, double scale = 1}) =>
    GetMaterialApp(
      theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
      locale: const Locale('zh', 'Hans'),
      localizationsDelegates: const [
        S.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: S.delegate.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => AppDialog.show(dialog),
            child: const Text('Open'),
          ),
        ),
      ),
    );
