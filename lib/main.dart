import 'dart:async';

import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/localization/language.dart';
import 'package:canokey_console/helper/localization/preserving_app_localization_delegate.dart';
import 'package:canokey_console/helper/services/log_navigation_observer.dart';
import 'package:canokey_console/helper/services/navigation_service.dart';
import 'package:canokey_console/helper/storage/local_storage.dart';
import 'package:canokey_console/helper/theme/app_notifier.dart';
import 'package:canokey_console/helper/theme/app_theme.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/theme/theme_customizer.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/helper/utils/apple_device.dart';
import 'package:canokey_console/helper/utils/audio.dart';
import 'package:canokey_console/helper/utils/logging.dart';
import 'package:canokey_console/helper/utils/rust_license.dart';
import 'package:canokey_console/helper/utils/screenshot_mode.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/webusb_dummy.dart'
    if (dart.library.html) 'package:canokey_console/helper/webusb.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/routes.dart';
import 'package:canokey_console/src/rust/frb_generated.dart';
import 'package:canokey_console/views/layout/layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'package:loader_overlay/loader_overlay.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  LucideIcons.forceCompileTimeTreeShaking();
  final log = Logging.logger('Application');
  final previousErrorHandler = FlutterError.onError;
  FlutterError.onError = (details) {
    log.e(
      'Flutter framework error',
      error: details.exception,
      stackTrace: details.stack,
    );
    previousErrorHandler?.call(details);
  };
  log.i('CanoKey Console started');
  if (ScreenshotMode.enabled) {
    WidgetsFlutterBinding.ensureInitialized();
    await RustLib.init();
    await LocalStorage.init();
    ThemeCustomizer.instance.theme = ThemeMode.light;
    ThemeCustomizer.instance.currentLanguage = Language.languages[1];
    runApp(
      ChangeNotifierProvider<AppNotifier>(
        create: (context) => AppNotifier(),
        child: const MyApp(),
      ),
    );
    return;
  }

  await runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      await RustLib.init();
      await LocalStorage.init();
      ThemeCustomizer.instance.theme = LocalStorage.getThemeMode();
      Language.init();
      LicenseRegistry.addLicense(() => parseRustLicenses());
      await AppleDevice.initialize();

      if (!isWeb()) {
        SmartCard.startReaders();
        if (isAndroidApp()) {
          SmartCard.startAndroidNfcHandler();
          Audio.init();
        }
      } else {
        Layout.notSupported = !await isWebUsbAvailable();
        if (!Layout.notSupported) {
          WebUSB.onDisconnect = SmartCard.onWebUSBDisconnected;
        }
      }

      Widget app = ChangeNotifierProvider<AppNotifier>(
        create: (context) => AppNotifier(),
        child: MyApp(),
      );

      runApp(app);
    },
    (exception, stackTrace) {
      log.e(
        'Unhandled application error',
        error: exception,
        stackTrace: stackTrace,
      );
    },
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static final _navigationObserver = LogNavigationObserver();

  @override
  Widget build(BuildContext context) {
    return Consumer<AppNotifier>(
      builder: (_, notifier, _) {
        final colors = ThemeCustomizer.instance.brightness == Brightness.dark
            ? AppTheme.darkTheme.colorScheme
            : AppTheme.lightTheme.colorScheme;
        return GlobalLoaderOverlay(
          overlayColor: AppDialog.barrierColor,
          overlayWidgetBuilder: (_) => Center(
            child: SizedBox.square(
              dimension: 32,
              child: CircularProgressIndicator(
                color: colors.brand,
                backgroundColor: colors.surface,
                strokeWidth: 3,
              ),
            ),
          ),
          child: GetMaterialApp(
            title: 'CanoKey Console',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: notifier.themeMode,
            navigatorKey: NavigationService.navigatorKey,
            navigatorObservers: [_navigationObserver],
            initialRoute: ScreenshotMode.enabled
                ? ScreenshotMode.initialRoute
                : LocalStorage.getStartPage() ?? '/',
            locale: ThemeCustomizer.instance.currentLanguage.locale,
            getPages: getPageRoute(),
            builder: (ctx, child) {
              NavigationService.registerContext(ctx);
              return child!;
            },
            localizationsDelegates: const [
              PreservingAppLocalizationDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: S.delegate.supportedLocales,
          ),
        );
      },
    );
  }
}
