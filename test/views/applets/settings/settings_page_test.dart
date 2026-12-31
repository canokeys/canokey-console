import 'package:canokey_console/controller/applets/settings/settings_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/storage/local_storage.dart';
import 'package:canokey_console/helper/theme/app_notifier.dart';
import 'package:canokey_console/helper/theme/app_theme.dart';
import 'package:canokey_console/helper/theme/theme_customizer.dart';
import 'package:canokey_console/helper/utils/screenshot_mode.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/main.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:canokey_console/models/webauthn.dart';
import 'package:canokey_console/src/rust/api/protocol.dart'
    show DeviceFeatures, ProductKind, CardMedium;
import 'package:canokey_console/views/applets/settings/dialogs/applet_switches_dialog.dart';
import 'package:canokey_console/views/applets/settings/dialogs/sm2_config_dialog.dart';
import 'package:canokey_console/views/applets/settings/settings_page.dart';
import 'package:canokey_console/views/applets/settings/widgets/action_card.dart';
import 'package:canokey_console/views/applets/settings/widgets/info_card.dart';
import 'package:canokey_console/views/applets/settings/widgets/settings_card.dart';
import 'package:canokey_console/views/layout/left_bar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SettingsController extends SettingsController {
  int identifications = 0;
  final resets = <(Applet, String)>[];
  @override
  Future<void> resetApplet(
    Applet applet, {
    required String expectedSerial,
  }) async {
    resets.add((applet, expectedSerial));
  }

  @override
  Future<String?> identifyForReset(CardMedium medium) async {
    identifications++;
    return null;
  }

  Map<Func, bool>? submittedSwitches;
  @override
  void onReady() {}
  @override
  Future<void> changeSwitches(Map<Func, bool> values) async {
    submittedSwitches = values;
  }
}

class _Sm2SettingsController extends SettingsController {
  int sm2Reads = 0;
  @override
  void onReady() {}
  @override
  Future<WebAuthnSm2Config?> readSm2Config() async {
    sm2Reads++;
    return const WebAuthnSm2Config(enabled: true, curveId: 9, algoId: -54);
  }
}

class _LifecycleSettingsController extends SettingsController {
  int refreshes = 0;
  @override
  Future<void> doRefreshData() async {
    refreshes++;
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalStorage.init();
    Get.testMode = true;
    PackageInfo.setMockInitialValues(
      appName: 'CanoKey',
      packageName: 'org.canokeys.console',
      version: '1.0',
      buildNumber: '1',
      buildSignature: '',
    );
  });
  tearDown(Get.reset);

  testWidgets(
    'appearance works without a key and tracks the system on demand',
    (tester) async {
      tester.view.physicalSize = const Size(1366, 1000);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final previousMode = ThemeCustomizer.instance.theme;
      addTearDown(() {
        ThemeCustomizer.instance.theme = previousMode;
      });

      await LocalStorage.setStartPage('/settings');
      ThemeCustomizer.instance.theme = LocalStorage.getThemeMode();
      Get.put<SettingsController>(_SettingsController());
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppNotifier(),
          child: const MyApp(),
        ),
      );
      await tester.pumpAndSettle();
      Brightness brightness() =>
          Theme.of(tester.element(find.byType(SettingsPage))).brightness;
      expect(brightness(), Brightness.dark);
      expect(find.byType(InfoCard), findsNothing);
      expect(find.text(S.current.settingsThemeSystem), findsOneWidget);

      final appearance = find.text(S.current.settingsAppearance);
      await tester.ensureVisible(appearance);
      await tester.tap(appearance);
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.current.settingsThemeLight));
      await tester.pumpAndSettle();
      expect(brightness(), Brightness.dark);
      await tester.tap(find.text(S.current.save));
      await tester.pumpAndSettle();
      expect(LocalStorage.getThemeMode(), ThemeMode.light);
      expect(find.text(S.current.settingsThemeLight), findsOneWidget);
      expect(brightness(), Brightness.light);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(brightness(), Brightness.light);

      await tester.tap(appearance);
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.current.settingsThemeSystem));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.current.save));
      await tester.pumpAndSettle();
      expect(LocalStorage.getThemeMode(), ThemeMode.system);
      expect(brightness(), Brightness.dark);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(brightness(), Brightness.light);

      await tester.tap(appearance);
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.current.settingsThemeDark));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.current.save));
      await tester.pumpAndSettle();
      expect(LocalStorage.getThemeMode(), ThemeMode.dark);
      expect(brightness(), Brightness.dark);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Air exposes only NFC routes without a global NFC switch', (
    tester,
  ) async {
    const air = DeviceFeatures(
      kind: ProductKind.air,
      usb: false,
      nfc: true,
      nfcSwitch: false,
      ndef: true,
      pass: false,
      keyboard: false,
      webusb: false,
      touch: false,
      led: false,
      featureMask: 0x34,
      factoryReset: true,
    );
    final controller = _SettingsController()
      ..polled = true
      ..key = _legacyKey('4.0.0', features: air);
    Get.put<SettingsController>(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text('LED'), findsNothing);
    expect(find.text('NFC'), findsNothing);
    expect(find.text(S.current.settingsResetPass), findsNothing);
    final reset = find.text(S.current.settingsResetAll);
    final previousConnection = SmartCard.connectionType;
    addTearDown(() => SmartCard.connectionType = previousConnection);
    SmartCard.connectionType = ConnectionType.nfc;
    await Scrollable.ensureVisible(tester.element(reset));
    await tester.pumpAndSettle();
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(find.text(S.current.settingsResetAirPrompt), findsOneWidget);
    expect(find.text(S.current.settingsResetAllPrompt), findsNothing);
    // Switching to a direct USB key must invalidate the NFC confirmation.
    SmartCard.connectionType = ConnectionType.ccid;
    await tester.tap(find.text(S.current.settingsResetConfirm));
    await tester.pumpAndSettle();
    expect(find.text(S.current.settingsResetFailed), findsOneWidget);
    await tester.tap(find.text(S.current.cancel));
    await tester.pumpAndSettle();
    // Let the reset failure notice clear before opening another dialog.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    final switches = find.text(S.current.settingsAppletSwitches);
    await Scrollable.ensureVisible(tester.element(switches), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(switches);
    await tester.pumpAndSettle();
    final dialog = find.byType(AppletSwitchesDialog);
    expect(dialog, findsOneWidget);
    Finder inDialog(String label) =>
        find.descendant(of: dialog, matching: find.text(label));
    expect(inDialog('USB'), findsNothing);
    expect(inDialog('Pass'), findsNothing);
    expect(inDialog('NFC'), findsNWidgets(2));
    expect(inDialog('NFC Tag'), findsOneWidget);
    await tester.tap(inDialog('NFC').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.current.save));
    await tester.pump();
    expect(controller.submittedSwitches, {Func.pivNfcSwitch: false});
  });

  for (final firmware in ['1.0.0', '1.5.2', '1.6.2', '3.0.0']) {
    testWidgets('$firmware shows applet switches when NDEF is supported', (
      tester,
    ) async {
      Get.put<SettingsController>(
        _SettingsController()
          ..polled = true
          ..key = _legacyKey(firmware),
      );
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(
        find.text(S.current.settingsAppletSwitches),
        firmware == '1.0.0' ? findsNothing : findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final enabled in [true, false]) {
    testWidgets('1.6.2 can submit NDEF ${enabled ? 'disable' : 'enable'}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1536, 1200);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = _SettingsController()
        ..polled = true
        ..key = _legacyKey('1.6.2', ndefEnabled: enabled);
      Get.put<SettingsController>(controller);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(S.current.settingsAppletSwitches));
      await tester.tap(find.text(S.current.settingsAppletSwitches));
      await tester.pumpAndSettle();
      final dialog = find.byType(AppletSwitchesDialog);
      expect(dialog, findsOneWidget);
      expect(
        find.descendant(of: dialog, matching: find.text('NFC Tag')),
        findsOneWidget,
      );
      final checkbox = find.descendant(
        of: dialog,
        matching: find.byType(Checkbox),
      );
      expect(checkbox, findsOneWidget);
      expect(tester.widget<Checkbox>(checkbox).value, enabled);
      await tester.tap(checkbox);
      await tester.pump();
      expect(controller.submittedSwitches, isNull);
      await tester.tap(find.text(S.current.save));
      await tester.pump();
      expect(controller.submittedSwitches, {Func.ndefEnabled: !enabled});
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'web settings refresh on each page entry with a retained controller',
    (tester) async {
      final controller = Get.put<SettingsController>(
        _LifecycleSettingsController(),
        permanent: true,
      ) as _LifecycleSettingsController;
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(controller.refreshes, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(controller.refreshes, 2);
      await tester.pumpWidget(const SizedBox.shrink());
      await Get.delete<SettingsController>(force: true);
    },
    skip: !kIsWeb,
  );

  testWidgets('settings adapt to desktop, mobile, dark mode and large text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    Get.put<SettingsController>(
      _SettingsController()
        ..polled = true
        ..key = ScreenshotMode.canoKey(),
    );
    for (final (size, dark, scale) in [
      (const Size(2048, 1200), false, 1.0),
      (const Size(390, 844), false, 1.0),
      (const Size(390, 844), true, 1.0),
      (const Size(320, 844), false, 2.0),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(_app(dark: dark, scale: scale));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await Scrollable.ensureVisible(tester.element(find.byType(InfoCard)));
      await tester.pumpAndSettle();
      final info = tester.getRect(find.byType(InfoCard));
      final actions = tester.getRect(find.byType(ActionCard).first);
      final deviceSettings = tester.getRect(find.byType(SettingsCard));
      if (size.width >= 1200) {
        final sidebar = tester.getRect(find.byType(LeftBar));
        expect(
          deviceSettings.left - sidebar.right,
          closeTo(size.width - info.right, 1),
        );
        expect(info.left - deviceSettings.right, inInclusiveRange(40, 56));
        expect(info.top, deviceSettings.top);
        expect(actions.right, deviceSettings.right);
      } else {
        expect(deviceSettings.top, greaterThan(info.bottom));
        expect(actions.top, greaterThan(deviceSettings.bottom));
      }
      final usage = tester.widget<LinearProgressIndicator>(
        find.descendant(
          of: find.byType(InfoCard),
          matching: find.byType(LinearProgressIndicator),
        ),
      );
      expect(usage.value, closeTo(14 / 124, 0.001));
      final pin = find.text(S.current.deviceAdminPin);
      await tester.ensureVisible(pin);
      await tester.pumpAndSettle();
      expect(pin.hitTestable(), findsOneWidget);
      final preferences = tester.getTopLeft(
        find.text(S.current.settingsOtherSettings),
      );
      expect(preferences.dy, greaterThan(tester.getBottomLeft(pin).dy));
      expect(
        tester.getTopLeft(find.text(S.current.settingsResetAll)).dy,
        greaterThan(preferences.dy),
      );
      expect(find.text('CanoKey Canary'), findsOneWidget);
      expect(find.text('4294967295'), findsOneWidget);
      await tester.ensureVisible(find.text(S.current.deviceDetails));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.current.deviceDetails));
      await tester.pumpAndSettle();
      expect(find.text('230A454D4D313633202018694B'), findsOneWidget);
      await tester.tap(find.text(S.current.deviceDetails));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Reset CanoKey'));
      await tester.pumpAndSettle();
      expect(find.text('Reset CanoKey').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'only supported reset targets are offered and selection alone never resets the key',
    (tester) async {
      final controller = _SettingsController()
        ..polled = true
        ..key = _legacyKey('1.6.2');
      Get.put<SettingsController>(controller);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      final s = S.current;
      final single = find.text(s.settingsResetSingle);
      expect(find.text(s.settingsResetPIV), findsNothing);
      await tester.ensureVisible(single);
      await tester.pumpAndSettle();
      await tester.tap(single);
      await tester.pumpAndSettle();
      expect(find.text('Pass').hitTestable(), findsNothing);
      await tester.tap(find.text('PIV').hitTestable().last);
      await tester.pumpAndSettle();
      expect(find.text(s.settingsResetApplet('PIV')), findsOneWidget);
      expect(controller.resets, isEmpty);
      await tester.tap(find.text(s.settingsResetPIV).last);
      await tester.pumpAndSettle();
      expect(controller.resets, [(Applet.piv, controller.key.sn)]);
    },
  );

  testWidgets('device settings still open their dialogs', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1536, 1200);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    Get.put<SettingsController>(
      _SettingsController()
        ..polled = true
        ..key = ScreenshotMode.canoKey(),
    );
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('LED'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('WebAuthn SM2 settings open their dialog from device settings', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1536, 1200);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = Get.put<SettingsController>(
      _Sm2SettingsController()
        ..polled = true
        ..key = ScreenshotMode.canoKey(),
    ) as _Sm2SettingsController;
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(S.current.settingsWebAuthnSm2Support));
    await tester.pumpAndSettle();
    expect(controller.sm2Reads, 0);
    await tester.tap(find.text(S.current.settingsWebAuthnSm2Support));
    await tester.pumpAndSettle();
    expect(controller.sm2Reads, 1);
    expect(find.byType(Sm2ConfigDialog), findsOneWidget);
    await tester.tap(find.text(S.current.cancel));
    await tester.pumpAndSettle();
    expect(find.byType(Sm2ConfigDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unsupported NFC reset is blocked before identification', (
    tester,
  ) async {
    final previous = SmartCard.connectionType;
    final device = SmartCard.device.value;
    addTearDown(() {
      SmartCard.connectionType = previous;
      SmartCard.device.value = device;
    });
    SmartCard.connectionType = ConnectionType.nfc;
    SmartCard.device.value = const DeviceFeatures(
      kind: ProductKind.nano,
      usb: true,
      nfc: true,
      nfcSwitch: false,
      ndef: true,
      pass: false,
      keyboard: false,
      webusb: true,
      touch: true,
      led: true,
      featureMask: 0,
      factoryReset: false,
    );
    final controller = _SettingsController();
    Get.put<SettingsController>(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    final reset = find.text(S.current.settingsResetAll);
    await tester.ensureVisible(reset);
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(find.text(S.current.notSupportedInNFC), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(controller.identifications, 0);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('disconnected settings retain local preferences and recovery', (
    tester,
  ) async {
    Get.put<SettingsController>(_SettingsController());
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.byType(InfoCard), findsNothing);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Reset CanoKey'), findsOneWidget);
    expect(find.text('Reset PIV'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

CanoKey _legacyKey(
  String firmware, {
  bool ndefEnabled = true,
  DeviceFeatures? features,
}) => CanoKey(
  model: features?.kind == ProductKind.air ? 'CanoKey Air' : 'CanoKey',
  features: features,
  featureSwitchesSupported: features != null,
  sn: 'FFFFFFFF',
  chipId: '0102',
  firmwareVersion: firmware,
  functionSetVersion: CanoKey.functionSetFromFirmwareVersion(firmware),
  ledOn: true,
  hotpOn: false,
  ndefReadonly: false,
  ndefEnabled: ndefEnabled,
  webusbLandingEnabled: false,
  keyboardWithReturn: false,
  sigTouch: false,
  decTouch: false,
  autTouch: false,
  touchCacheTime: 0,
  nfcEnabled: true,
);

Widget _app({bool dark = false, double scale = 1}) => GetMaterialApp(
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
  home: const SettingsPage(),
);
