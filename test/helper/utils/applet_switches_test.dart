@Tags(['native'])
library;

import 'dart:convert';

import 'package:canokey_console/helper/utils/admin_card.dart';
import 'package:canokey_console/helper/utils/apdu_transport.dart';
import 'package:canokey_console/helper/utils/applet_switches.dart';
import 'package:canokey_console/helper/utils/card_session.dart';
import 'package:canokey_console/helper/utils/protocol_operation.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:canokey_console/src/rust/api/protocol.dart';
import 'package:canokey_console/src/rust/frb_generated.dart';
import 'package:convert/convert.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() => RustLib.init());
  tearDownAll(RustLib.dispose);
  tearDown(() => SmartCard.connectionType = ConnectionType.none);

  for (final (model, link, mask) in [
    ('Dev', CardMedium.usb, 0x2B),
    ('Nano', CardMedium.usb, 0x2B),
    ('Canary', CardMedium.usb, 0x3F),
    ('Canary', CardMedium.nfc, 0x3F),
    ('Air', CardMedium.nfc, 0x34),
    ('Card', CardMedium.nfc, 0x34),
  ]) {
    test(
      '$model on $link limits switches independently of enabled bits',
      () async {
        final transport = _Transport([
          '9000',
          '342E302E309000',
          '${hex.encode(utf8.encode('CanoKey $model'))}9000',
          '010203049000',
          '0100000100009000',
        ]);
        await CardSessions().run((session) async {
          session.bind(transport.transceive, medium: link);
          final client = AdminCardClient(
            transport: transport,
            lease: session.lease,
          );
          final status = await AppletSwitches.readStatus(client: client);
          final available = status.functionSet;
          final actualMask = CanoKey.featureBits.entries
              .where((entry) => available.contains(entry.key))
              .fold(0, (bits, entry) => bits | entry.value);
          expect(actualMask, mask);
          expect(available.contains(Func.ndefEnabled), mask != 0x2B);
          expect(available.contains(Func.keyboardKeymap), mask != 0x34);
          expect(available.contains(Func.led), mask != 0x34);
          expect(available.contains(Func.nfcSwitch), mask == 0x3F);
          expect(
            available.contains(Func.factoryReset),
            link == CardMedium.usb || model == 'Air',
          );
          expect(status.pivEnabled, isFalse);
          final allOn = AppletSwitchStatus.fromConfig(
            firmwareVersion: status.firmwareVersion,
            functionSetVersion: status.functionSetVersion,
            config: const [1, 0, 0, 1, 0, 0xff],
            device: status.device,
            medium: link,
          );
          expect(allOn.passEnabled, mask != 0x34);
          expect(allOn.openPgpNfcEnabled, mask != 0x2B);
          expect(allOn.pivUsbEnabled, mask != 0x34);
          expect(allOn.pivEnabled, isTrue);
          if (model == 'Air') {
            final count = transport.commands.length;
            await expectLater(
              client.configure(pin: '123456', featureMask: 1, featureValues: 1),
              throwsA(isA<ProtocolException>()),
            );
            expect(
              transport.commands.length,
              count,
              reason: 'No SELECT or PIN',
            );
          }
        });
      },
    );
  }

  test('legacy firmware does not read the feature configuration', () async {
    final transport = _Transport([
      '9000',
      '${hex.encode(utf8.encode('3.0.0'))}9000',
      '43616e6f4b65799000',
      '010203049000',
    ]);
    final client = AdminCardClient(transport: transport);
    final status = await client.withSession(
      () => AppletSwitches.readStatus(client: client),
    );
    expect(transport.commands, [
      '00A4040005F00000000000',
      '0031000000',
      '0031010000',
      '0032000000',
    ]);
    expect(status.functionSetVersion, FunctionSetVersion.v4);
    expect(status.featureSwitchesSupported, isFalse);
    expect(status.passEnabled, isTrue);
    expect(status.pivEnabled, isTrue);
  });

  test(
    'reads current feature switches once and distinguishes USB from NFC',
    () async {
      // Pass, OpenPGP NFC and PIV USB enabled; the other three bits disabled.
      final transport = _Transport([
        '9000',
        '${hex.encode(utf8.encode('3.1.0'))}9000',
        '43616e6f4b65799000',
        '010203049000',
        '01000001000d9000',
      ]);
      final client = AdminCardClient(transport: transport);
      final status = await client.withSession(
        () => AppletSwitches.readStatus(client: client),
      );
      expect(transport.commands, [
        '00A4040005F00000000000',
        '0031000000',
        '0031010000',
        '0032000000',
        '0042000000',
      ]);
      expect(status.featureSwitchesSupported, isTrue);
      expect(status.passEnabled, isTrue);
      expect(status.webAuthnEnabled, isFalse);
      SmartCard.connectionType = ConnectionType.ccid;
      expect(status.openPgpEnabled, isFalse);
      expect(status.pivEnabled, isTrue);
      SmartCard.connectionType = ConnectionType.nfc;
      expect(status.openPgpEnabled, isTrue);
      expect(status.pivEnabled, isFalse);
    },
  );

  test('missing feature bytes keep applets enabled for compatibility', () {
    for (final version in FunctionSetVersion.values) {
      final status = AppletSwitchStatus.fromConfig(
        firmwareVersion: const FirmwareVersion(3, 1, 0),
        functionSetVersion: version,
        config: const [0, 0, 0, 0, 0],
      );
      expect(status.featureSwitchesSupported, isFalse);
      expect([
        status.passEnabled,
        status.openPgpUsbEnabled,
        status.openPgpNfcEnabled,
        status.pivUsbEnabled,
        status.pivNfcEnabled,
        status.webAuthnEnabled,
      ], everyElement(isTrue));
    }
  });
}

class _Transport implements ApduTransport {
  _Transport(this.responses);
  final List<String> responses;
  final List<String> commands = [];
  @override
  Future<String> transceive(String capdu) async {
    commands.add(capdu);
    return responses.removeAt(0);
  }
}
