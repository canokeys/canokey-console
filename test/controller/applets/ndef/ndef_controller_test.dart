import 'dart:convert';

import 'package:canokey_console/controller/applets/ndef/ndef_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/storage/local_storage.dart';
import 'package:canokey_console/helper/utils/admin_card.dart';
import 'package:canokey_console/helper/utils/ndef_card.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/models/ndef.dart';
import 'package:canokey_console/src/rust/frb_generated.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:ndef/ndef.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NdefClient extends NdefCardClient {
  bool readOnly = false;
  int writes = 0;

  @override
  Future<NdefCardData?> read() async => NdefCardData(
    maxMessageLength: 1022,
    readOnly: readOnly,
    message: NdefDocument([NdefDocument.textRecord('on card', language: 'en')])
        .encode(),
  );

  @override
  Future<bool> write(Uint8List message) async {
    writes++;
    return true;
  }
}

class _AdminClient extends AdminCardClient {
  _AdminClient(this.ndef, this.serial);

  final _NdefClient ndef;
  final String Function() serial;
  final changes = <bool>[];

  @override
  Future<void> prepare() async {}

  @override
  Future<String> readSerialFromCard() async => serial();

  @override
  Future<bool> verifyPin(String pin) async => pin == '123456';

  @override
  Future<void> setNdefReadOnly(bool readOnly, {required String pin}) async {
    expect(pin, '123456');
    changes.add(readOnly);
    ndef.readOnly = readOnly;
  }
}

void main() {
  test('editing records updates their order and marks the document dirty', () {
    final controller = NdefController();
    final first = TextRecord(text: 'first');
    final second = TextRecord(text: 'second');
    controller.addRecord(first);
    controller.addRecord(second);
    controller.moveRecord(0, 1);
    expect(controller.records, [second, first]);
    controller.removeRecord(0);
    expect(controller.records, [first]);
    expect(controller.dirty, isTrue);
    controller.updateRecord(0, second);
    expect(controller.records, [second]);
  });

  testWidgets(
    'NFC draft and read-only changes stay bound to the original card',
    (tester) async {
      await tester.runAsync(RustLib.init);
      addTearDown(RustLib.dispose);
      await tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        await LocalStorage.init();
      });
      Get.testMode = true;
      SmartCard.connectionType = ConnectionType.none;
      SmartCard.nfcState = NfcState.idle;
      const channel = MethodChannel('flutter_nfc_kit/method');
      final messenger = tester.binding.defaultBinaryMessenger;
      var serial = '01020304';
      messenger.setMockMethodCallHandler(channel, (call) async {
        return switch (call.method) {
          'poll' => jsonEncode({
            'type': 'iso7816',
            'id': '00',
            'standard': 'ISO 14443',
          }),
          'transceive' =>
            (call.arguments as Map)['data'].toString().startsWith('0032')
                ? '${serial}9000'
                : '9000',
          'setIosAlertMessage' || 'finish' => null,
          _ => throw StateError('Unexpected ${call.method}'),
        };
      });
      final ndef = _NdefClient();
      final admin = _AdminClient(ndef, () => serial);
      final controller = NdefController(client: ndef, adminClient: admin);
      addTearDown(() {
        controller.onClose();
        messenger.setMockMethodCallHandler(channel, null);
        SmartCard.connectionType = ConnectionType.none;
        SmartCard.nfcState = NfcState.mute;
        Get.reset();
      });
      await tester.pumpWidget(
        GetMaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [S.delegate],
          home: const Scaffold(),
        ),
      );
      await tester.pumpAndSettle();

      await controller.refreshData();
      final originalSerial = controller.cardSerial!;
      await controller.updatePinCache(originalSerial, '123456', false);
      final draft = NdefDocument.textRecord('draft', language: 'en');
      controller.addRecord(draft);
      await controller.refreshData();
      expect(controller.records.last, same(draft));

      serial = '05060708';
      await controller.save();
      expect(ndef.writes, 0);
      expect(controller.records.last, same(draft));
      expect(controller.dirty, isTrue);
      expect(
        await controller.changeReadOnly(true, expectedSerial: originalSerial),
        isFalse,
      );
      expect(admin.changes, isEmpty);

      serial = originalSerial;
      expect(
        await controller.changeReadOnly(true, expectedSerial: originalSerial),
        isTrue,
      );
      expect(controller.readOnly, isTrue);
      expect(controller.canSave, isFalse);
      expect(
        await controller.changeReadOnly(false, expectedSerial: originalSerial),
        isTrue,
      );
      expect(controller.canSave, isTrue);
      expect(controller.records.last, same(draft));

      await controller.save();
      expect(ndef.writes, 1);
      expect(controller.dirty, isFalse);

      controller.addRecord(draft);
      serial = '05060708';
      await controller.discardDraftAndRefresh();
      expect(controller.cardSerial, serial);
      expect(controller.records, hasLength(1));
      expect(controller.dirty, isFalse);
      Prompts.dismissTransientPrompt();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
    tags: ['native'],
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
