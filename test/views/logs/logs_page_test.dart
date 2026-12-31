import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/app_theme.dart';
import 'package:canokey_console/helper/utils/apdu_log.dart';
import 'package:canokey_console/helper/utils/logging.dart';
import 'package:canokey_console/views/logs/logs_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:logger/logger.dart';

Widget _app(
  LogStore store, {
  Locale locale = const Locale('en'),
  double scale = 1,
}) => GetMaterialApp(
  theme: AppTheme.lightTheme,
  locale: locale,
  localizationsDelegates: const [
    S.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: S.delegate.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: LogsPage(store: store),
);

void main() {
  setUp(() {
    Get.testMode = true;
  });
  tearDown(Get.reset);

  testWidgets(
    'copy respects the selection and redacts identifiers by default',
    (tester) async {
      final store = LogStore();
      addTearDown(store.dispose);
      final trace = ApduLog(DiagnosticLogger('USB', store: store).d);
      await trace.exchange('0020000006313233343536', () async => '63C2');
      final payload = '0123456789ABCDEF' * 450;
      store.record('USB', LogEvent(Level.trace, payload));
      store.record(
        'USB',
        LogEvent(Level.info, 'SN: 12345678. Connected to 01020304'),
      );
      store.record(
        'OATH:Controller',
        LogEvent(Level.info, 'Successfully added Google:alex@example.org'),
      );
      await tester.pumpWidget(_app(store));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.readOnly, isTrue);
      expect(field.maxLines, isNull);
      expect(field.controller!.text, contains(payload));
      final styled = field.controller!.buildTextSpan(
        context: tester.element(find.byType(TextField)),
        withComposing: false,
      );
      // Syntax highlighting must not shift the offsets used by copy-selection.
      expect(styled.toPlainText(), store.text);
      expect(find.byType(ExpansionTile), findsNothing);
      expect(find.byType(Switch), findsOneWidget);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(store.enabled, isFalse);
      store.record('USB', LogEvent(Level.trace, 'Paused event'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(field.controller!.text, isNot(contains('Paused event')));

      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final index = store.text.indexOf('SW=63C2');
      field.controller!.selection = TextSelection(
        baseOffset: index,
        extentOffset: index + 7,
      );
      await tester.pump();
      await tester.tap(find.byTooltip(S.current.logsSelection));
      await tester.pumpAndSettle();
      expect(copied, 'SW=63C2');
      field.controller!.selection = const TextSelection.collapsed(offset: 0);
      await tester.pump();
      await tester.tap(find.byTooltip(S.current.logsSafe));
      await tester.pumpAndSettle();
      expect(copied, isNot(contains('alex@example.org')));
      expect(copied, isNot(contains('SN: 12345678')));
      expect(copied, isNot(contains('01020304')));
      expect(copied, contains(payload));
      expect(copied, contains('0020000006<redacted>'));
      expect(copied, contains('SW=63C2'));
      expect(copied, isNot(contains('313233343536')));

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      store.record('USB', LogEvent(Level.trace, 'Resumed event'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(field.controller!.text, contains('Resumed event'));
      await tester.tap(find.byType(PopupMenuButton<bool>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.current.logsClear));
      await tester.pumpAndSettle();
      expect(store.entries, isNotEmpty);
      await tester.tap(find.text(S.current.logsClear).last);
      await tester.pumpAndSettle();
      expect(field.controller!.text, isEmpty);
      expect(store.entries, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('viewer follows store updates', (tester) async {
    final store = LogStore();
    addTearDown(store.dispose);
    store.record('Test', LogEvent(Level.trace, 'Initial event'));
    await tester.pumpWidget(_app(store));
    await tester.pumpAndSettle();
    final controller = tester
        .widget<TextField>(find.byType(TextField))
        .controller!;
    expect(controller.text, store.text);
    store.record('Test', LogEvent(Level.trace, 'New event'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.text, store.text);
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(360, 640),
    const Size(1200, 800),
    const Size(740, 360),
  ]) {
    testWidgets('Chinese logs fit $size with enlarged text', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final store = LogStore();
      addTearDown(store.dispose);
      store.record(
        'Console:helper:storage',
        LogEvent(Level.trace, 'A long message ${'description ' * 100}'),
      );
      await tester.pumpWidget(
        _app(store, locale: const Locale('zh', 'Hans'), scale: 1.3),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      tester.view.viewInsets = FakeViewPadding(bottom: size.height * 0.45);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
