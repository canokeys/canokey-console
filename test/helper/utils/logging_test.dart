import 'package:canokey_console/helper/utils/apdu_log.dart';
import 'package:canokey_console/helper/utils/logging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';

class _Output extends LogOutput {
  final lines = <String>[];
  @override
  void output(OutputEvent event) => lines.addAll(event.lines);
}

void main() {
  late LogStore store;
  setUp(() => store = LogStore());
  tearDown(() => store.dispose());

  test('long messages, errors and stacks reach storage and the console', () {
    final output = _Output();
    final logger = DiagnosticLogger('SmartCard', store: store, output: output);
    final payload = 'reader diagnostics ' * 300;
    final error = PlatformException(
      code: '500',
      message: 'Reader unavailable',
      details: {'reader': 'test reader'},
    );
    final stack = StackTrace.fromString(
      '#0 f (file:///Users/private-account/secret.dart:2:1)',
    );
    logger.e(payload, error: error, stackTrace: stack);
    for (final text in [store.text, output.lines.join('\n')]) {
      expect(text, contains(payload));
      expect(text, contains(error.toString()));
      expect(text, contains(stack.toString()));
    }
  });

  test(
    'both log outputs distinguish public and private CTAP continuations',
    () async {
      final output = _Output();
      final logger = DiagnosticLogger(
        'SmartCard',
        store: store,
        output: output,
      );
      final trace = ApduLog(logger.d);
      Future<String> exchange(String c, String r) =>
          trace.exchange(c, () async => r);
      await exchange('00A4040008F043414E4F464944', '6A82');
      await exchange('00A4040008A0000006472F0001', '5532465F56329000');
      await exchange('801000000104', '00A16102');
      await exchange('80C0000002', '01029000');
      await exchange('801000000606A201020201', '00A103089000');
      await exchange('801000000C06A3010202050344DEADBEEF', '00CAFEBABE6104');
      await exchange('80C0000004', '112233449000');
      for (final text in [store.text, output.lines.join('\n')]) {
        expect(text, contains('00A4040008F043414E4F464944'));
        expect(text, contains('SW=6A82'));
        expect(text, contains('00A4040008A0000006472F0001'));
        expect(text, contains('CTAP=00 data=A1'));
        expect(text, contains('data=0102'));
        expect(text, contains('CTAP=00 data=A10308'));
        expect(text, contains('06A301020205<redacted>'));
        expect(text, contains('SW=6104 (7 bytes) CTAP=00 <redacted>'));
        expect(text, isNot(matches(RegExp('DEADBEEF|CAFEBABE|11223344'))));
      }
    },
  );

  test(
    'APDU envelopes and public settings survive selective masking',
    () async {
      final trace = ApduLog(
        (line) => store.record('Card', LogEvent(Level.debug, line)),
      );
      Future<String> exchange(String c, String r) =>
          trace.exchange(c, () async => r);
      await exchange('00A4040005F000000000', '9000');
      await exchange('0042000000', '01000001003F9000');
      await exchange('0020000006313233343536', '63C2');
      await exchange('00440100070204DEADBEEF01', '9000');
      await exchange('0043000000', '0104DEADBEEF01039000');
      await exchange('00A4040007A0000005272101', '79030502017104DEADBEEF9000');
      await exchange('000100000E7104DEADBEEF73062106DEADBEEF', '9000');
      await exchange('00013000067904DEADBEEF', 'DEADBEEF9000');
      await exchange('00A4040005A000000308', '9000');
      await exchange('00DB3FFF000004DEADBEEF0000', '9000');
      final text = store.text;
      expect(text, contains('data=01000001003F'));
      expect(text, contains('0020000006<redacted>'));
      expect(text, contains('SW=63C2'));
      expect(text, contains('00440100070204<redacted>01'));
      expect(text, contains('data=0104<redacted>0103'));
      expect(text, contains('79030502017104<redacted>'));
      expect(text, contains('7104<redacted>73062106<redacted>'));
      expect(text, contains('0001300006<redacted>'));
      expect(text, contains('00DB3FFF000004<redacted>0000'));
      expect(text, isNot(contains('313233343536')));
      expect(text, isNot(contains('DEADBEEF')));
    },
  );

  test(
    'file changes, failed selects, chaining and invalid APDUs fail closed',
    () async {
      final lines = <String>[];
      final trace = ApduLog(lines.add);
      Future<String> exchange(String c, String r) =>
          trace.exchange(c, () async => r);
      await exchange('00A4040007D2760000850101', '9000');
      await exchange('00A4000C02E103', '9000');
      await exchange('00B000000F', '000F2000FF00FF0406E104040000009000');
      expect(lines.last, contains('data=000F2000FF00FF0406E10404000000'));
      await exchange('00A4000C02E104', '9000');
      await exchange('00B0000004', 'DEADBEEF9000');
      await exchange('00A4040005F000000000', '9000');
      await exchange('00A4040005A000000308', '6A82');
      await exchange('0042000000', 'DEADBEEF9000');
      await exchange('00A4040005DEADBEEF01', '9000');
      await exchange('10DB3FFF04DEADBEEF', '9000');
      await exchange('00A4040005DEADBEEF01', '9000');
      await exchange('00A4040008DEADBEEF01', 'DEADBEEF');
      await exchange('00A4040008DEADBEEF01', 'DEADBEEFX');
      expect(lines.join(), isNot(contains('DEADBEEF')));
    },
  );

  test('all levels are captured independently of the console filter', () {
    final previous = Logger.level;
    addTearDown(() => Logger.level = previous);
    Logger.level = Level.warning;
    final output = _Output();
    final logger = DiagnosticLogger(
      'Test',
      store: store,
      output: output,
      filter: ProductionFilter(),
    );
    for (final level in [
      Level.trace,
      Level.debug,
      Level.info,
      Level.warning,
      Level.error,
      Level.fatal,
    ]) {
      logger.log(level, 'message-${level.name}');
    }
    expect(store.entries, hasLength(6));
    expect(store.text, contains('[TRACE] [Test] message-trace'));
    expect(output.lines.join(), isNot(contains('message-trace')));
    expect(output.lines.join(), contains('message-warning'));
    expect(Logger.level, Level.warning);
  });

  test('recording switch retains text and leaves Debug output active', () {
    final output = _Output();
    final logger = DiagnosticLogger('Test', store: store, output: output);
    logger.i('Before pause');
    final before = store.text;
    store.setEnabled(false);
    logger.i('Console while paused');
    expect(store.text, before);
    expect(output.lines.join(), contains('Console while paused'));
    store.setEnabled(true);
    logger.t('After resume');
    expect(store.entries, hasLength(2));
    expect(store.text, contains('After resume'));
  });

  test('latest 500 events retain order and repeated events stay separate', () {
    for (var i = 0; i < 510; i++) {
      store.record('Test', LogEvent(Level.trace, 'Event $i'));
    }
    expect(store.entries, hasLength(500));
    expect(store.entries.first, endsWith('Event 10'));
    expect(store.entries.last, endsWith('Event 509'));
    final event = LogEvent(Level.trace, 'Repeated');
    store.record('Test', event);
    store.record('Test', event);
    expect(store.entries, hasLength(500));
    expect(store.entries.first, endsWith('Event 12'));
    expect(store.entries.sublist(498), everyElement(endsWith('Repeated')));
  });

  test('lazy and structured messages preserve contents and evaluate once', () {
    var calls = 0;
    final output = _Output();
    final logger = DiagnosticLogger('Test', store: store, output: output);
    logger.i(() {
      calls++;
      return {'pin': '987654'};
    });
    logger.i(['otpauth://totp/account?secret=ABCDEF']);
    expect(calls, 1);
    expect(store.entries.first, contains('{"pin":"987654"}'));
    expect(
      store.entries.last,
      contains('otpauth://totp/account?secret=ABCDEF'),
    );
    expect(output.lines.join(), contains('{"pin":"987654"}'));
  });

  testWidgets('notifications are batched', (tester) async {
    var notifications = 0;
    store.addListener(() => notifications++);
    for (var i = 0; i < 500; i++) {
      store.record('NFC', LogEvent(Level.trace, 'Step $i'));
    }
    expect(notifications, 0);
    await tester.pump(const Duration(milliseconds: 100));
    expect(notifications, 1);
  });

  testWidgets('disposing cancels pending notifications', (tester) async {
    final other = LogStore();
    var notifications = 0;
    other.addListener(() => notifications++);
    other.record('Test', LogEvent(Level.trace, 'Pending'));
    other.dispose();
    await tester.pump(const Duration(milliseconds: 100));
    expect(notifications, 0);
  });
}
