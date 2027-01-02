import 'package:canokey_console/controller/applets/oath/oath_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/app_theme.dart';
import 'package:canokey_console/helper/utils/apple_device.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:canokey_console/helper/widgets/poll_canokey_screen.dart';
import 'package:canokey_console/views/applets/oath/widgets/top_actions.dart'
    as oath;
import 'package:canokey_console/views/layout/layout.dart';
import 'package:canokey_console/views/layout/left_bar.dart';
import 'package:canokey_console/views/layout/top_bar.dart';
import 'package:canokey_console/views/starter_screen.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

void main() {
  setUp(() {
    Get.testMode = true;
  });

  tearDown(Get.reset);

  testWidgets('dark home exposes tasks without opening the drawer', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final theme = AppTheme.darkTheme;
    await tester.pumpWidget(
      GetMaterialApp(
        theme: theme,
        locale: const Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hans',
        ),
        localizationsDelegates: const [
          S.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: S.delegate.supportedLocales,
        home: const StarterScreen(),
        getPages: [
          GetPage(
            name: '/applets/oath',
            page: () => const Layout(title: 'OTP'),
          ),
        ],
      ),
    );

    await tester.pumpAndSettle();
    final hint = find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byIcon(LucideIcons.timer),
    );
    expect(find.text(S.current.homeSelect), findsOneWidget);
    expect(find.text('OTP').hitTestable(), findsOneWidget);
    expect(find.text(S.current.taskOtp), findsOneWidget);
    final color = tester.widget<Icon>(hint).color!;
    final background = theme.scaffoldBackgroundColor;
    expect(
      (color.computeLuminance() + .05) / (background.computeLuminance() + .05),
      greaterThanOrEqualTo(3),
    );
    await tester.tap(find.text('OTP'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, '/applets/oath');
    expect(find.byType(TopBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  for (final dark in [false, true]) {
    for (final size in [const Size(1366, 1024), const Size(1024, 1366)]) {
      testWidgets('iPad status area stays uniform ($size, dark: $dark)', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        tester.view.viewPadding = const FakeViewPadding(top: 24);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetViewPadding);
        await tester.pumpWidget(
          GetMaterialApp(
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            locale: const Locale('en'),
            localizationsDelegates: const [
              S.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: S.delegate.supportedLocales,
            home: Layout(child: const SizedBox(height: 3000)),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.getTopLeft(find.byType(LeftBar)).dy, 24);
        expect(tester.getTopLeft(find.byType(TopBar)).dy, 24);
        final statusBackground = find.ancestor(
          of: find.byType(LeftBar),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is ColoredBox &&
                widget.color ==
                    (dark ? AppTheme.darkTheme : AppTheme.lightTheme)
                        .scaffoldBackgroundColor,
          ),
        );
        expect(statusBackground, findsOneWidget);
        expect(tester.getRect(statusBackground), Offset.zero & size);

        final expectedBrightness = dark ? Brightness.dark : Brightness.light;
        expect(
          SystemChrome.latestStyle?.statusBarBrightness,
          expectedBrightness,
        );
        final contentScroll = find
            .descendant(
              of: find.byType(Layout),
              matching: find.byType(SingleChildScrollView),
            )
            .last;
        await tester.drag(contentScroll, const Offset(0, -600));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(contentScroll).dy, 24);
        expect(tester.getTopLeft(find.byType(TopBar)).dy, 24);

        final dialogClosed = AppDialog.show(
          const AlertDialog(title: Text('Status bar test')),
        );
        await tester.pumpAndSettle();
        expect(
          SystemChrome.latestStyle?.statusBarBrightness,
          expectedBrightness,
        );
        Get.back();
        await tester.pumpAndSettle();
        await dialogClosed;
        expect(
          SystemChrome.latestStyle?.statusBarBrightness,
          expectedBrightness,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox.shrink());
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }
  }

  testWidgets('mobile top bar retains full targets and title', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      GetMaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          S.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: S.delegate.supportedLocales,
        home: Layout(
          title: 'OTP',
          topActions: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: const Key('action-1'),
                onPressed: () {},
                icon: const Icon(Icons.sort),
              ),
              PopupMenuButton<void>(
                key: const Key('action-2'),
                icon: const Icon(Icons.add),
                itemBuilder: (_) => const [],
              ),
            ],
          ),
          child: const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pump();

    for (final key in const ['action-1', 'action-2']) {
      expect(tester.getSize(find.byKey(Key(key))), const Size(48, 48));
    }

    final title = find.descendant(
      of: find.byType(TopBar),
      matching: find.text('OTP'),
    );
    final titleBox = tester.renderObject<RenderBox>(title);
    expect(
      titleBox.size.width,
      greaterThanOrEqualTo(titleBox.getMaxIntrinsicWidth(double.infinity)),
    );
    expect(tester.takeException(), isNull);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.resizeToAvoidBottomInset, isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'iPhone centers Read device and supports pull to refresh on short pages',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      AppleDevice.setIPadForTesting(false);
      addTearDown(() {
        AppleDevice.setIPadForTesting(false);
      });

      var refreshCount = 0;
      Future<void> read() async => refreshCount++;
      await tester.pumpWidget(
        GetMaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            S.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: S.delegate.supportedLocales,
          home: Layout(
            title: 'NFC Tag',
            onRefresh: read,
            child: PollCanoKeyScreen(
              key: const Key('refresh-content'),
              onRead: read,
            ),
          ),
        ),
      );
      await tester.pump();

      final scrollView = find.byType(CustomScrollView);
      expect(scrollView, findsOneWidget);
      final scrollViewWidget = tester.widget<CustomScrollView>(scrollView);
      expect(scrollViewWidget.physics, isA<BouncingScrollPhysics>());
      expect(
        scrollViewWidget.slivers.whereType<CupertinoSliverRefreshControl>(),
        hasLength(1),
      );
      final content = find.byKey(const Key('refresh-content'));
      expect(tester.getSize(scrollView).height, greaterThan(700));
      expect(content, findsOneWidget);
      final scrollCenter = tester.getCenter(scrollView);
      final button = find.widgetWithText(FilledButton, S.current.readDevice);
      expect(tester.getCenter(button).dx, closeTo(scrollCenter.dx, 0.5));
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      expect(refreshCount, 0);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(refreshCount, 1);
      final target = find.text(
        'Pull down or tap Read device, then hold your iPhone near your CanoKey, '
        'or insert it into the USB port',
      );
      expect(tester.getCenter(target).dy, lessThan(scrollCenter.dy - 60));
      expect(
        tester.getTopLeft(target).dy,
        greaterThan(tester.getTopLeft(scrollView).dy),
      );

      final initialTargetTop = tester.getTopLeft(target).dy;
      final gesture = await tester.startGesture(tester.getCenter(target));
      await gesture.moveBy(const Offset(0, 300));
      await tester.pump();
      expect(tester.getTopLeft(target).dy, greaterThan(initialTargetTop));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(refreshCount, 2);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('iPad uses the macOS USB connection prompt', (tester) async {
    AppleDevice.setIPadForTesting(true);
    SmartCard.connectionError = null;
    addTearDown(() {
      AppleDevice.setIPadForTesting(false);
      SmartCard.connectionError = null;
    });

    await tester.pumpWidget(
      GetMaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          S.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: S.delegate.supportedLocales,
        home: const Scaffold(body: PollCanoKeyScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('Insert your CanoKey into the USB port'), findsOneWidget);
    expect(find.textContaining('iPhone'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('large top bar clears the status area and sizes refresh action', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1366, 1024);
    tester.view.viewPadding = const FakeViewPadding(top: 24);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewPadding);

    await tester.pumpWidget(
      GetMaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          S.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: S.delegate.supportedLocales,
        home: Layout(
          topActions: TopBarRefreshButton(onPressed: () async {}),
          child: const SizedBox(height: 100),
        ),
      ),
    );
    await tester.pump();

    expect(tester.getTopLeft(find.byType(TopBar)).dy, 24);
    expect(
      tester.getSize(
        find.descendant(
          of: find.byType(TopBarRefreshButton),
          matching: find.byType(IconButton),
        ),
      ),
      const Size.square(48),
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('non-iOS layouts do not enable pull to refresh', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      GetMaterialApp(
        home: Layout(
          onRefresh: () async {},
          child: const SizedBox(height: 100),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(CupertinoSliverRefreshControl), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('keyboard insets do not rebuild page content', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);

    var buildCount = 0;
    await tester.pumpWidget(
      GetMaterialApp(
        home: Layout(
          child: Builder(
            builder: (context) {
              MediaQuery.of(context);
              buildCount++;
              return const SizedBox(height: 100);
            },
          ),
        ),
      ),
    );
    expect(buildCount, 1);

    tester.view.viewInsets = const FakeViewPadding(bottom: 360);
    await tester.pump();

    expect(buildCount, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('OTP shortcuts have separate full touch targets', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(368, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = OathController()..polled = true;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        localizationsDelegates: const [S.delegate],
        supportedLocales: S.delegate.supportedLocales,
        home: Scaffold(
          body: oath.TopActions(
            controller: controller,
            onQrScan: () {},
            onScreenCapture: () {},
            onManualAdd: () {},
          ),
        ),
      ),
    );
    await tester.pump();

    // Tooltip wraps only the visible icon. IconButton includes the padded hit area.
    Rect target(String tooltip) => tester.getRect(
      find.ancestor(
        of: find.byTooltip(tooltip),
        matching: find.byType(IconButton),
      ),
    );
    final add = target(S.current.oathAddAccount);
    final more = target(
      MaterialLocalizations.of(tester.element(find.byType(oath.TopActions)))
          .moreButtonTooltip,
    );
    expect(add.size, const Size.square(48));
    expect(more.size, const Size.square(48));
    expect(add.overlaps(more), isFalse);
    expect(add.center.dy, more.center.dy);
    await tester.tapAt(add.centerRight - const Offset(1, 0));
    await tester.pumpAndSettle();
    expect(find.text(S.current.oathAddManually), findsOneWidget);
    await tester.tapAt(const Offset(360, 700));
    await tester.pumpAndSettle();
    await tester.tapAt(more.centerLeft + const Offset(1, 0));
    await tester.pumpAndSettle();
    expect(find.text(S.current.oathSetCode), findsOneWidget);
    expect(tester.takeException(), isNull);

    controller.timerController.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
