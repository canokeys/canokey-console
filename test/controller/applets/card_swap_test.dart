@Tags(['native'])
library;

import 'dart:async';
import 'dart:convert';

import 'package:canokey_console/controller/applets/oath/oath_controller.dart';
import 'package:canokey_console/controller/applets/settings/settings_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/localization/language.dart';
import 'package:canokey_console/helper/storage/local_storage.dart';
import 'package:canokey_console/helper/theme/theme_customizer.dart';
import 'package:canokey_console/helper/utils/admin_card.dart';
import 'package:canokey_console/helper/utils/oath_card.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/utils/screenshot_mode.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:canokey_console/models/oath.dart';
import 'package:canokey_console/src/rust/frb_generated.dart';
import 'package:canokey_console/views/applets/oath/oath_page.dart';
import 'package:canokey_console/views/applets/oath/widgets/oath_item_card.dart';
import 'package:canokey_console/views/applets/settings/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _AdminClient extends AdminCardClient {
  String? target;
  @override
  Future<void> prepare() async {}
  @override
  Future<String> readSerialFromCard() async => SmartCard.connectedSerial!;
  int checks = 0;
  @override
  Future<bool> verifyPin(String pin) async {
    checks++;
    return pin == '111111';
  }

  @override
  Future<void> resetApplet(Applet applet, {required String pin}) async {
    target = SmartCard.connectedSerial;
  }
}

class _OathClient extends OathCardClient {
  String? target;
  @override
  Future<void> delete(String name, {Uint8List? key}) async {
    target = SmartCard.connectedSerial;
  }

  @override
  Future<void> prepare() async {}

  @override
  Future<OathSelection> select() async =>
      const OathSelection(version: OathVersion.v1, requiresCode: false);

  @override
  Future<List<OathCalculatedEntry>> calculateAll(
    String challengeHex, {
    Uint8List? key,
  }) async {
    return target != null
        ? []
        : [_TotpEntry(SmartCard.connectedSerial == '01020304' ? 123456 : null)];
  }
}

class _TotpEntry implements OathCalculatedEntry {
  const _TotpEntry(this.rawCode);

  @override
  final int? rawCode;
  @override
  String get name => 'Example:alex';
  @override
  int get digits => 6;
  @override
  bool get isHotp => false;
  @override
  bool get requiresTouch => rawCode == null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => RustLib.init());
  tearDownAll(RustLib.dispose);
  for (final task in ['delete OTP', 'reset OTP', 'refresh OTP']) {
    testWidgets('NFC card swap during $task', (tester) async {
      const channel = MethodChannel('flutter_nfc_kit/method');
      const audio = MethodChannel('org.canokeys.console/audio');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      Get.testMode = true;
      SmartCard.connectionType = ConnectionType.none;
      SmartCard.nfcState = NfcState.idle;
      SharedPreferences.setMockInitialValues({});
      await LocalStorage.init();

      final reset = task == 'reset OTP';
      final client = _OathClient();
      final admin = _AdminClient();
      final controller = OathController(
        client: client,
        now: () => DateTime.fromMillisecondsSinceEpoch(31000),
      );
      if (reset) {
        // A previously read NFC key retains the NFC transport while the user
        // chooses the app. "none" clears polled data at the next timer tick.
        SmartCard.connectionType = ConnectionType.nfc;
        Get.put<SettingsController>(
          SettingsController(client: admin)
            ..polled = true
            ..key = ScreenshotMode.canoKey(),
        );
        await LocalStorage.setPinCache('05060708', 'ADMIN', '111111');
        await LocalStorage.setPinCache('05060708', 'OATH', 'keep');
        await LocalStorage.setPinCache('FFFFFFFF', 'ADMIN', '111111');
        PackageInfo.setMockInitialValues(
          appName: 'CanoKey',
          packageName: 'org.canokeys.console',
          version: '1',
          buildNumber: '1',
          buildSignature: '',
        );
        ThemeCustomizer.instance.currentLanguage = Language.languages.first;
      } else {
        Get.put<OathController>(controller);
      }
      await tester.pumpWidget(
        GetMaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [S.delegate],
          home: reset ? const SettingsPage() : const OathPage(),
        ),
      );
      await tester.pumpAndSettle();
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        messenger.setMockMethodCallHandler(audio, null);
        SmartCard.connectionType = ConnectionType.none;
        SmartCard.nfcState = NfcState.mute;
        Prompts.stopPromptAndroidPolling();
        Prompts.dismissTransientPrompt();
        Get.reset();
      });
      final polls = <Completer<String>>[];
      var serial = '01020304';
      messenger.setMockMethodCallHandler(audio, (_) async => null);
      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'poll':
            final tag = Completer<String>();
            polls.add(tag);
            return tag.future;
          case 'transceive':
            final command = (call.arguments as Map)['data'] as String;
            return command.startsWith('0032') ? '${serial}9000' : '9000';
          case 'setIosAlertMessage':
          case 'finish':
            return null;
        }
        throw StateError('Unexpected ${call.method}');
      });
      Future<T> scan<T>(Future<T> action) async {
        await tester.pump();
        polls.last.complete(
          jsonEncode({'type': 'iso7816', 'id': '00', 'standard': 'ISO 14443'}),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        final result = await action;
        await tester.pump(const Duration(milliseconds: 100));
        return result;
      }

      try {
        if (reset) {
          final button = find.text(S.current.settingsResetSingle);
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          await tester.tap(button);
          await tester.pumpAndSettle();
          await tester.tap(
            find.descendant(
              of: find.byType(AppDialogSurface),
              matching: find.text(Applet.oath.name),
            ),
          );
          await tester.pumpAndSettle();
        } else {
          expect(find.text(S.current.iosPollCanoKeyPrompt), findsOneWidget);
          expect(find.byTooltip(S.current.refresh), findsNothing);
          await tester.tap(find.text(S.current.readDevice));
          await scan(Future<void>.value());
          expect(find.text('123 456'), findsOneWidget);
          if (task == 'refresh OTP') {
            final old = controller.oathMap.values.single;
            serial = '05060708';
            await scan(controller.refreshData());
            final current = controller.oathMap.values.single;
            expect(current.requireTouch, isTrue);
            expect(controller.copyableCode(current), isEmpty);
            expect(controller.copyableCode(old), isEmpty);
            expect(find.text('123 456'), findsNothing);
            return;
          }
          await tester.tap(
            find.byTooltip(
              MaterialLocalizations.of(
                tester.element(find.byType(OathItemCard)),
              ).moreButtonTooltip,
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text(S.current.delete));
          await tester.pumpAndSettle();
        }
        final original = reset ? 'FFFFFFFF' : '01020304';
        final dialog = find.byType(AppDialogSurface);
        expect(dialog, findsOneWidget);
        expect(
          find.descendant(
            of: dialog,
            matching: find.textContaining(
              int.parse(original, radix: 16).toString(),
            ),
          ),
          findsNothing,
        );
        Future<void> submit(String sn) async {
          serial = sn;
          await tester.tap(
            find
                .text(
                  reset
                      ? S.current.settingsResetOATH
                      : S.current.deleteOtpAccount,
                )
                .last,
          );
          await scan(Future<void>.value());
        }

        await submit('05060708');
        expect(find.text(S.current.useOriginalCard), findsOneWidget);
        expect(admin.checks, 0);
        expect(admin.target, isNull);
        expect(client.target, isNull);
        if (reset) expect(LocalStorage.getPinCache('05060708', 'OATH'), 'keep');
        Prompts.dismissTransientPrompt();
        await tester.pumpAndSettle();
        if (reset) {
          // The card can change after the first scan, while entering the PIN.
          await LocalStorage.setPinCache(original, 'ADMIN', null);
          await submit(original);
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextFormField), '111111');
          serial = '05060708';
          await tester.tap(find.text(S.current.confirm));
          await scan(Future<void>.value());
          await tester.pumpAndSettle();
          expect(find.text(S.current.useOriginalCard), findsOneWidget);
          expect(admin.checks, 0);
          expect(admin.target, isNull);
          Prompts.dismissTransientPrompt();
          await tester.pumpAndSettle();
          await LocalStorage.setPinCache(original, 'ADMIN', '111111');
        }
        await submit(original);
        expect(reset ? admin.target : client.target, original);
      } finally {
        if (reset) {
          Get.delete<SettingsController>(force: true);
          controller.timerController.dispose();
        } else {
          Get.delete<OathController>(force: true);
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 6));
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }
}
