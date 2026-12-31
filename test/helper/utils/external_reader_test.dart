@Tags(['native'])
library;

import 'dart:async';

import 'package:canokey_console/controller/applets/settings/settings_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/storage/local_storage.dart';
import 'package:canokey_console/helper/utils/applet_switches.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/utils/webauthn_card.dart';
import 'package:canokey_console/src/rust/frb_generated.dart';
import 'package:canokey_console/views/layout/reader_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ccid');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final selection = SmartCard.readers;
  const reader = 'ACS PICC';
  late bool air;
  late int id;
  late List<String> devices;
  late List<String> commands;
  late String serial;
  late bool deny;
  late int opens;
  late int lostSelections;
  Completer<void>? connectGate;

  Future<void> status(String state) async {
    await messenger.handlePlatformMessage(
      'ccid',
      channel.codec.encodeMethodCall(
        MethodCall('slotStatus', {'id': id, 'reader': reader, 'state': state}),
      ),
      (_) {},
    );
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> until(ReaderState state) async {
    for (var i = 0; i < 100 && selection.state != state; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(selection.state, state);
  }

  setUpAll(() => RustLib.init());
  tearDownAll(RustLib.dispose);
  setUp(() async {
    SharedPreferences.setMockInitialValues({'external_reader': reader});
    await LocalStorage.init();
    air = false;
    serial = '01020304';
    opens = 0;
    lostSelections = 0;
    deny = false;
    commands = [];
    devices = [reader, 'CanoKey USB'];
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'listReaders':
          return devices;
        case 'openReader':
          opens++;
          if (deny) throw PlatformException(code: 'CCID_USB_PERMISSION_DENIED');
          id = call.arguments['id'] as int;
          return {'id': id, 'reader': reader, 'state': 'absent'};
        case 'connectWatched':
          expect(call.arguments['id'], id);
          await connectGate?.future;
          return null;
        case 'disconnectWatched':
        case 'closeReader':
          expect(call.arguments['id'], id);
          return null;
        case 'transceive':
          final command = call.arguments['capdu'] as String;
          commands.add(command);
          if (air) {
            if (command == '0031000000') return '342E302E309000';
            if (command == '0031010000') return '43616E6F4B6579204169729000';
            if (command == '0042000000') return '0000000100349000';
            if (command == '801000000104') {
              return '00A20181684649444F5F325F300350244EB29EE0904E4981FE1F20F8D3B8F49000';
            }
          }
          if (command == '0031000000') return '332E302E309000';
          if (command == '0031010000') return '43616E6F4B65799000';
          if (command == '0032000000' && lostSelections > 0) {
            lostSelections--;
            return '6D00';
          }
          return command == '0032000000' ? '${serial}9000' : '9000';
        default:
          fail('Unexpected transport call ${call.method}');
      }
    });
  });
  tearDown(() async {
    devices = [];
    await selection.select(null);
    messenger.setMockMethodCallHandler(channel, null);
  });

  testWidgets(
    'reader menu opens only the selected slot and restores automatic mode',
    (tester) async {
      devices = [reader];
      expect(LocalStorage.preferences.containsKey('external_reader'), isFalse);
      SmartCard.pollCcid().cancel();
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: [S.delegate],
          home: Scaffold(
            body: SizedBox(width: 260, child: ReaderSelector(condensed: false)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.current.readerAutomatic));
      await tester.pumpAndSettle();
      expect(opens, 0);
      await tester.tapAt(tester.getCenter(find.text(reader)));
      await tester.pumpAndSettle();
      expect(find.text(S.current.readerWaiting), findsOneWidget);
      expect(selection.selected, reader);
      expect(LocalStorage.preferences.containsKey('external_reader'), isFalse);
      expect(commands, isEmpty);
      await tester.tap(find.text(reader));
      await tester.pumpAndSettle();
      await tester.tapAt(
        tester.getCenter(find.text(S.current.readerAutomatic)),
      );
      await tester.pumpAndSettle();
      // Closing the slot cancels the platform stream outside the fake clock.
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(selection.state, ReaderState.automatic);
      expect(selection.selected, isNull);
      expect(opens, 1);
    },
  );

  test(
    'external CCID uses Air NFC permissions and standard FIDO SELECT',
    () async {
      air = true;
      await selection.select(reader);
      await until(ReaderState.waiting);
      await status('present');
      await until(ReaderState.connected);
      await SmartCard.process((_) async {
        final switches = await AppletSwitches.readStatus();
        expect(switches.openPgpEnabled, isTrue);
        expect(switches.pivEnabled, isTrue);
        await WebAuthnCardClient().getInfo();
      });
      expect(commands.where((c) => c.startsWith('00A4040008')), [
        '00A4040008A0000006472F0001',
      ]);
      expect(SmartCard.device.value?.keyboard, isFalse);
      await status('absent');
      await until(ReaderState.waiting);
      expect(SmartCard.device.value, isNull);
    },
  );

  test('reinserted card recovers a lost Admin selection only once', () async {
    await selection.select(reader);
    await until(ReaderState.waiting);
    lostSelections = 1;
    await status('present');
    await until(ReaderState.connected);
    expect(commands.map((c) => c.substring(0, 4)), [
      '00A4',
      '0032',
      '00A4',
      '0032',
    ]);
    await status('absent');
    lostSelections = 2;
    await status('present');
    await until(ReaderState.failed);
    expect(SmartCard.connectionType, ConnectionType.none);
  });

  test(
    'switching during connection stops the old probe before SELECT',
    () async {
      devices = [reader];
      await selection.select(reader);
      await until(ReaderState.waiting);
      final gate = connectGate = Completer<void>();
      await status('present');
      final switched = selection.select(null);
      gate.complete();
      await switched;
      connectGate = null;
      expect(commands, isEmpty);
      expect(SmartCard.connectionType, ConnectionType.none);
    },
  );

  test(
    'external slot owns the connection and a swap cancels pending PIN input',
    () async {
      await selection.select(reader);
      await until(ReaderState.waiting);
      await status('present');
      await until(ReaderState.connected);
      expect(SmartCard.usesNfc, isTrue);
      final started = Completer<void>();
      final submit = Completer<void>();
      var submitted = false;
      final action = SmartCard.process((sn) async {
        expect(sn, serial);
        started.complete();
        await submit.future;
        await SmartCard.withInputCard<bool>(sn, () async {
          submitted = true;
          return true;
        });
      });
      await started.future.timeout(const Duration(seconds: 3));
      await status('absent');
      expect(SmartCard.connectionType, ConnectionType.none);
      serial = 'AABBCCDD';
      await status('present');
      submit.complete();
      await expectLater(action, throwsStateError);
      expect(submitted, isFalse);
      await until(ReaderState.connected);
      String? current;
      await SmartCard.process((sn) async {
        current = sn;
      });
      expect(current, serial);
      await status('unavailable');
      await until(ReaderState.unavailable);
      expect(selection.selected, reader);
    },
  );

  test(
    'external authentication reuses only the matching serial and applet',
    () async {
      await selection.select(reader);
      await until(ReaderState.waiting);
      final settings = SettingsController();
      await settings.updatePinCache(serial, '123456', false);
      await LocalStorage.setPinCache('AABBCCDD', 'ADMIN', '654321');
      await LocalStorage.setPinCache('AABBCCDD', 'OATH', 'othertag');

      for (final sn in ['01020304', 'AABBCCDD', '01020304']) {
        serial = sn;
        await status('present');
        await until(ReaderState.connected);
        await SmartCard.process((current) async {
          expect(await settings.authenticate(current), isTrue);
          expect(
            settings.adminPinForCurrentLease,
            sn == '01020304' ? '123456' : '654321',
          );
        });
        await status('absent');
        await until(ReaderState.waiting);
      }
      expect(LocalStorage.getPinCache('01020304', 'ADMIN'), isNull);

      await status('present');
      await until(ReaderState.connected);
      commands.clear();
      await expectLater(
        SmartCard.process((sn) async {
          serial = 'AABBCCDD';
          await settings.authenticate(sn);
        }),
        throwsStateError,
      );
      expect(commands.where((c) => c.startsWith('0020')), isEmpty);
    },
  );

  test('USB permission denial waits for explicit retry, never falls back to a different key', () async {
    deny = true;
    await selection.select(reader);
    await until(ReaderState.denied);
    await SmartCard.process((_) async => fail('No card should be selected'));
    expect(commands, isEmpty);
    deny = false;
    await selection.select(reader);
    await until(ReaderState.waiting);
    await status('present');
    await until(ReaderState.connected);
    serial = '09080706';
    await expectLater(
      SmartCard.process((_) async => fail('Swapped card')),
      throwsStateError,
    );
    expect(SmartCard.connectionType, ConnectionType.none);
  });
}
