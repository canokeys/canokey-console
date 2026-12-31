import 'package:canokey_console/controller/applets/oath/oath_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/storage/local_storage.dart';
import 'package:canokey_console/helper/theme/app_theme.dart';
import 'package:canokey_console/models/oath.dart';
import 'package:canokey_console/views/applets/oath/dialogs/add_account_dialog.dart';
import 'package:canokey_console/views/applets/oath/oath_page.dart';
import 'package:canokey_console/views/applets/oath/widgets/oath_account_list.dart';
import 'package:canokey_console/views/applets/oath/widgets/oath_item_card.dart';
import 'package:canokey_console/views/layout/top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timer_controller/timer_controller.dart';

class _Controller extends OathController {
  bool expired = false;
  final calculations = <(String, OathType)>[];
  @override
  String copyableCode(OathItem item) => expired ? "" : item.code;

  @override
  void onReady() {}
  @override
  Future<String> calculate(String name, OathType type) async {
    calculations.add((name, type));
    return '';
  }
}

void main() {
  setUp(() async {
    Get.testMode = true;
    SharedPreferences.setMockInitialValues({});
    await LocalStorage.init();
  });
  tearDown(Get.reset);

  testWidgets('OTP form counts UTF-8 bytes including the separator', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final submitted = <(String, int)>[];
    final account = '名' * 20;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: AddAccountDialog(
            initialIssuer: 'abc',
            initialAccount: '${account}x',
            initialSecret: 'JBSWY3DPEHPK3PXP',
            onAddAccount:
                (name, secret, type, algo, digits, touch, counter) async {
                  submitted.add((name, digits));
                },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.current.save));
    await tester.pumpAndSettle();
    expect(find.text(S.current.oathTooLong), findsOneWidget);
    expect(submitted, isEmpty);
    await tester.enterText(find.byType(TextFormField).at(1), account);
    await tester.tap(find.text('4'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.current.save));
    await tester.pumpAndSettle();
    expect(submitted, [('abc:$account', 4)]);
  });

  testWidgets('OTP rows align copy targets and stack codes on phones', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = _Controller();
    addTearDown(controller.timerController.dispose);
    final accounts = {
      for (var i = 0; i < 7; i++)
        'Account $i': OathItem(
          'Service $i',
          'jdoe@example.com',
          code: '721026',
        ),
    };
    for (final width in [368.0, 720.0, 1200.0, 1700.0]) {
      tester.view.physicalSize = Size(width, 1600);
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: SingleChildScrollView(
              child: OathAccountList(
                accounts: accounts,
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final cards = find.byType(OathItemCard);
      final first = tester.getRect(cards.first);
      expect(first.width, width);
      expect(
        tester.getTopLeft(cards.at(1)).dy,
        greaterThanOrEqualTo(first.bottom),
      );
      final copies = find.byTooltip(S.current.copy);
      expect(
        tester.getCenter(copies.first).dx,
        closeTo(tester.getCenter(copies.at(1)).dx, 1),
      );
      final identity = tester.getRect(find.text('Service 0'));
      final code = tester.getRect(find.text('721 026').first);
      if (width < 720) {
        expect(code.top, greaterThan(identity.bottom));
      } else {
        expect(code.left, greaterThan(identity.right));
        expect(code.top, lessThan(identity.bottom));
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('code formatting, copy and countdown preserve the raw OTP', (
    tester,
  ) async {
    final controller = _Controller();
    addTearDown(controller.timerController.dispose);
    controller.timerController.value = TimerValue(
      remaining: 23,
      unit: TimerUnit.second,
    );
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
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: OathItemCard(
            controller: controller,
            name: 'Google:account',
            item: OathItem('Google', 'account', code: '021026'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('021 026'), findsOneWidget);
    expect(find.text('23'), findsOneWidget);
    await tester.tap(find.byTooltip(S.current.copy));
    await tester.pump();
    expect(copied, '021026');
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    copied = null;
    controller.expired = true;
    await tester.tap(find.byTooltip(S.current.copy));
    await tester.pump();
    expect(copied, isNull);
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    controller.timerController.value = TimerValue(
      remaining: 22,
      unit: TimerUnit.second,
    );
    await tester.pump();
    expect(find.text('22'), findsOneWidget);
    controller.expired = false;
    for (final item in [
      OathItem('HOTP', 'account', type: OathType.hotp, code: '00123456'),
      OathItem('Steam', 'account', code: 'ABCDE'),
    ]) {
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: OathItemCard(
              controller: controller,
              name: item.issuer,
              item: item,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(S.current.copy));
      await tester.pump();
      expect(copied, item.code);
      expect(controller.calculations, isEmpty);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('HOTP and touch-required credentials retain calculate actions', (
    tester,
  ) async {
    final controller = _Controller();
    addTearDown(controller.timerController.dispose);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: OathAccountList(
            controller: controller,
            accounts: {
              'hotp': OathItem('HOTP', 'account', type: OathType.hotp),
              'touch': OathItem('TOTP', 'account', requireTouch: true),
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final copies = find.byTooltip(S.current.copy);
    expect(copies, findsNWidgets(2));
    for (final target in tester.widgetList<IconButton>(
      find.ancestor(of: copies, matching: find.byType(IconButton)),
    )) {
      expect(target.onPressed, isNull);
    }
    expect(controller.calculations, isEmpty);
    await tester.tap(find.byTooltip(S.current.otpNext));
    await tester.tap(find.byTooltip(S.current.otpTouch));
    expect(controller.calculations, [
      ('hotp', OathType.hotp),
      ('touch', OathType.totp),
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'long names, eight-digit and Steam codes fit mobile and large text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 1400);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = _Controller();
      addTearDown(controller.timerController.dispose);
      for (final dark in [false, true]) {
        await tester.pumpWidget(
          _app(
            Scaffold(
              body: SingleChildScrollView(
                child: OathAccountList(
                  controller: controller,
                  accounts: {
                    'long': OathItem(
                      'Very long issuer ' * 10,
                      'long-email-address' * 10,
                      code: '12345678',
                    ),
                    'steam': OathItem('Steam', 'account', code: 'ABCDE'),
                  },
                ),
              ),
            ),
            dark: dark,
            scale: 2,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('1234 5678'), findsOneWidget);
        expect(find.text('ABCDE'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('desktop OTP keeps Add Account with the toolbar actions', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Get.put<OathController>(_Controller()..polled = true);
    tester.view.physicalSize = const Size(575, 800);
    await tester.pumpWidget(_app(const OathPage(), route: '/applets/oath'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'retained');
    for (final width in [
      575.0,
      576.0,
      767.0,
      768.0,
      1023.0,
      1024.0,
      1440.0,
      868.0,
    ]) {
      tester.view.physicalSize = Size(width, 800);

      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsOneWidget);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'retained',
      );
      final add = find.byTooltip(S.current.oathAddAccount);
      expect(add, findsOneWidget);
      expect(
        find.descendant(of: find.byType(TopBar), matching: add).hitTestable(),
        findsOneWidget,
      );
      if (width >= 868) {
        expect(find.text(S.current.oathAddAccount), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.byTooltip(S.current.oathAddAccount));
    await tester.pumpAndSettle();
    expect(find.text(S.current.oathAddByScreen), findsOneWidget);
    await tester.tap(find.text(S.current.oathAddManually));
    await tester.pumpAndSettle();
    expect(find.byType(AddAccountDialog), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('empty page retains add methods and filters accounts', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = _Controller()..polled = true;
    Get.put<OathController>(controller);
    await tester.pumpWidget(_app(const OathPage(), route: '/applets/oath'));
    await tester.pumpAndSettle();
    expect(find.text(S.current.oathDescription), findsNothing);
    expect(find.byTooltip(S.current.oathAddAccount), findsOneWidget);
    expect(find.text(S.current.otpEmpty), findsOneWidget);
    await tester.tap(find.byTooltip(S.current.oathAddAccount));
    await tester.pumpAndSettle();
    expect(find.text(S.current.oathAddManually), findsOneWidget);
    Get.back();
    controller.oathMap['Google:account'] = OathItem(
      'Google',
      'account',
      code: '123456',
    );
    controller.update();
    await tester.pumpAndSettle();
    expect(find.byType(OathItemCard), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'missing');
    await tester.pumpAndSettle();
    expect(find.text(S.current.otpNoResults), findsOneWidget);
    controller.polled = false;
    controller.update();
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNothing);
    expect(find.byTooltip(S.current.oathAddAccount), findsNothing);
    controller.polled = true;
    controller.update();
    await tester.pumpAndSettle();
    expect(find.text("missing"), findsOneWidget);
    await tester.tap(find.text(S.current.clearSearch));
    await tester.pumpAndSettle();
    expect(find.byType(OathItemCard), findsOneWidget);
    expect(controller.calculations, isEmpty);
    expect(tester.takeException(), isNull);
  });
}

Widget _app(
  Widget child, {
  bool dark = false,
  double scale = 1,
  String? route,
}) => GetMaterialApp(
  theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
  locale: const Locale('en'),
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
  home: route == null ? child : null,
  initialRoute: route,
  getPages: route == null ? null : [GetPage(name: route, page: () => child)],
);
