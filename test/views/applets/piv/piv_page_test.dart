import 'dart:typed_data';

import 'package:canokey_console/controller/applets/piv/piv_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/app_theme.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/utils/piv_card.dart';
import 'package:canokey_console/helper/utils/piv_csr.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/helper/widgets/poll_canokey_screen.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:canokey_console/models/piv.dart';
import 'package:canokey_console/models/piv_macos_setup.dart';
import 'package:canokey_console/models/piv_signing_result.dart';
import 'package:canokey_console/models/piv_slot_review.dart';
import 'package:canokey_console/src/rust/frb_generated.dart';
import 'package:canokey_console/views/applets/piv.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_pin_management_card.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_slot_list_item.dart';
import 'package:canokey_console/views/applets/piv/widgets/piv_surface.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:loader_overlay/loader_overlay.dart';
import 'package:share_plus/share_plus.dart' show XFile;

import '../../../support/piv_certificate_api.dart';

void main() {
  setUp(() {
    Get.testMode = true;
    SmartCard.connectionType = ConnectionType.ccid;
  });

  tearDown(() {
    SmartCard.connectionType = ConnectionType.none;
    Get.reset();
  });

  for (final unblock in [false, true]) {
    testWidgets(
      'PIV ${unblock ? "unblock" : "change"} requires the current credential and matching new PINs',
      (tester) async {
        final controller = _TestPivController()
          ..polled = true
          ..legacyPinRetriesRemaining = unblock ? 0 : 3;
        _setFirmware(controller, '1.6.2');
        Get.put<PivController>(controller);
        await tester.pumpWidget(_app(theme: AppTheme.lightTheme));
        await tester.pumpAndSettle();
        final s = S.current;
        final action = find.text(unblock ? s.pivUnblockPin : s.changePin);
        await tester.ensureVisible(action);
        await tester.pumpAndSettle();
        await tester.tap(action);
        await tester.pumpAndSettle();

        final current = _inputField(unblock ? s.pivOldPUK : s.oldPin);
        final replacement = _inputField(s.newPin);
        final confirmation = _inputField(s.confirmNewPin);
        final save = find.widgetWithText(FilledButton, s.save);
        await tester.enterText(replacement, '654321');
        await tester.enterText(confirmation, '654321');
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(find.text(s.oathRequired), findsOneWidget);
        expect(controller.pinRequests, isEmpty);

        final credential = unblock ? '12345678' : '123456';
        await tester.enterText(current, credential);
        await tester.enterText(confirmation, '654320');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.text(s.pinConfirmationMismatch), findsOneWidget);
        expect(controller.pinRequests, isEmpty);

        await tester.enterText(confirmation, '654321');
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(controller.pinRequests, [(unblock, credential, '654321')]);
      },
    );
  }

  testWidgets('manual rotation removing protection still requests PIN', (
    tester,
  ) async {
    final controller = _TestPivController()
      ..polled = true
      ..pinOnlyMode = true;
    _setFirmware(controller, '3.1.1');
    Get.put<PivController>(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    tester
        .widget<PivPinManagementCard>(find.byType(PivPinManagementCard))
        .onChangeManagementKey();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(S.current.pivManualManagementKey));
    await tester.tap(find.text(S.current.pivManualManagementKey));
    await tester.pumpAndSettle();
    expect(_inputField('PIN'), findsOneWidget);
    await tester.ensureVisible(
      find.text(S.current.pivStoreManagementKeyOnCard),
    );
    await tester.tap(find.text(S.current.pivStoreManagementKeyOnCard));
    await tester.pumpAndSettle();
    expect(
      _inputField('PIN'),
      findsOneWidget,
      reason: 'Controller always verifies PIN when an existing protected copy must be removed',
    );
  });

  testWidgets(
    '9E with only a certificate requires consent and offers recovery after an interrupted write',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = PivCertificateApi(notAfter: 'Jun  1 00:00:00 2025 +00:00');
      RustLib.initMock(api: api);
      addTearDown(RustLib.dispose);
      final controller = _TestPivController()
        ..polled = true
        ..certificates[0x9e] = api.certificate
        ..certificateBytes[0x9e] = api.certificate.bytes
        ..interrupted = true;
      _setFirmware(controller, '4.0.0');
      Get.put<PivController>(controller);
      await tester.pumpWidget(
        GlobalLoaderOverlay(child: _app(theme: AppTheme.lightTheme)),
      );
      await tester.pumpAndSettle();
      final s = S.current;
      Future<void> tap(String label) async {
        final f = find.text(label).last;
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tester.tap(_slotItem('9E'));
      await tester.pumpAndSettle();
      expect(find.textContaining(s.pivExpired), findsOneWidget);
      expect(find.text(s.pivExportCertificate).hitTestable(), findsOneWidget);
      await tap(s.pivSelfSign);
      expect(_inputField('PIN'), findsNothing);
      await tap(s.next);
      await tester.enterText(_inputField(s.pivCommonName), 'New identity');
      await tap(s.next);
      expect(find.text(s.pivWriteCertWarning), findsOneWidget);
      expect(find.text(s.pivWriteKeyWarning), findsNothing);
      await tester.enterText(_inputField('PIN'), '123456');
      final secret = find.descendant(
        of: _inputField(s.pivManagementKey),
        matching: find.byType(TextField),
      );
      expect(tester.widget<TextField>(secret).obscureText, isTrue);
      await tester.enterText(secret, '01' * 24);
      await tap(s.pivCreateCertificate);
      expect(controller.selfSignArguments, isNull);
      expect(find.text(s.pivExportCertificate), findsOneWidget);
      expect(find.text(s.pivCreateReplace), findsOneWidget);
      await tap(s.cancel);
      expect(controller.selfSignArguments, isNull);
      await tap(s.pivCreateCertificate);
      await tap(s.pivCreateReplace);
      expect(controller.selfSignArguments?['slot'], '9E');
      expect(find.text(s.pivCertPending), findsOneWidget);
      expect(find.text(s.pivCreateCertificate), findsNothing);
      await tap(s.pivCheckAgain);
      expect(controller.checks, 1);
      expect(find.text(s.pivExportCertificate).hitTestable(), findsOneWidget);
      expect(controller.selfSignCalls, 1);
    },
  );

  testWidgets(
    'CSR defaults to the existing signing key and requests only PIN',
    (tester) async {
      final controller = _TestPivController()
        ..polled = true
        ..slots[0x9a] = SlotInfo(
          0x9a,
          AlgorithmType.eccp256,
          PinPolicy.once,
          TouchPolicy.never,
          Origin.generated,
          [1, 2],
          false,
          0,
          0,
        );
      _setFirmware(controller, '4.0.0');
      Get.put<PivController>(controller);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      tester.widget<PivSlotListItem>(_slotItem('9A')).onTap();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(S.current.pivGenerateCsr));
      await tester.tap(find.text(S.current.pivGenerateCsr));
      await tester.pumpAndSettle();
      expect(find.text(S.current.pivWillKeepKey), findsOneWidget);
      expect(find.byType(DropdownButton<AlgorithmType>), findsNothing);
      await tester.tap(find.text(S.current.next));
      await tester.pumpAndSettle();
      await tester.enterText(_inputField(S.current.pivCommonName), 'CSR');
      await tester.tap(find.text(S.current.next));
      await tester.pumpAndSettle();
      expect(_inputField('PIN'), findsOneWidget);
      expect(_inputField(S.current.pivManagementKey), findsNothing);
      expect(find.text(S.current.pivWriteKeyWarning), findsNothing);
    },
  );

  testWidgets('stale empty slot must not silently overwrite a committed key', (
    tester,
  ) async {
    final controller = _TestPivController()
      ..polled = true
      ..failRefresh = true;
    _setFirmware(controller, '3.1.1');
    Get.put<PivController>(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    // A key was committed to 9D, but readback failed before publishing it.
    await controller.refreshAfterMutation();
    await tester.pumpAndSettle();
    expect(find.byType(PollCanoKeyScreen), findsNothing);
    expect(find.byType(PivPinManagementCard), findsOneWidget);
    expect(find.text(S.current.pivDataRefreshIncomplete), findsOneWidget);
    tester.widget<PivSlotListItem>(_slotItem('9D')).onTap();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(S.current.pivGenerateKey));
    await tester.tap(find.text(S.current.pivGenerateKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.current.next));
    await tester.pumpAndSettle();
    await tester.enterText(_inputField(S.current.pivManagementKey), '01' * 24);
    await tester.ensureVisible(find.text(S.current.pivGenerate));
    await tester.tap(find.text(S.current.pivGenerate));
    await tester.pumpAndSettle();
    expect(
      controller.keyGenerations,
      0,
      reason: 'No fresh slot check and no overwrite consent before dispatching a destructive generation',
    );
    expect(find.text(S.current.pivWriteKeyWarning), findsWidgets);
    await tester.tap(find.text(S.current.cancel).last);
    await tester.pumpAndSettle();
    expect(controller.keyGenerations, 0);
    await tester.tap(find.text(S.current.pivGenerate));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.current.pivReplaceKey));
    await tester.pumpAndSettle();
    expect(controller.keyGenerations, 1);
  });

  for (final remaining in [3, 0, null]) {
    testWidgets('legacy PIN remaining $remaining keeps total and PUK unknown', (
      tester,
    ) async {
      final controller = _TestPivController()
        ..polled = true
        ..legacyPinRetriesRemaining = remaining;
      _setFirmware(controller, '1.6.2');
      Get.put<PivController>(controller);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(
        find.text('${remaining ?? '—'} / —'),
        remaining == null ? findsNWidgets(2) : findsOneWidget,
      );
      if (remaining != null) expect(find.text('— / —'), findsOneWidget);
      expect(
        find.text('Blocked'),
        remaining == 0 ? findsOneWidget : findsNothing,
      );
      expect(
        find.text(S.current.pivUnblockPin),
        remaining == 0 ? findsOneWidget : findsNothing,
      );
      expect(
        find.text(S.current.changePin),
        remaining == 0 ? findsNothing : findsOneWidget,
      );
      expect(find.text(S.current.pivChangePUK), findsOneWidget);
      expect(controller.pinInfo, isNull);
      expect(controller.pukInfo, isNull);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (version, oid, bits, label) in [
    ('0.0.0+gcdc54046', '1.2.840.10045.2.1', 521, 'EC, 521 bits'),
    ('1.4.0', '1.2.840.113549.1.1.1', 2048, 'RSA, 2048 bits'),
  ]) {
    for (final width in [390.0, 1440.0]) {
      testWidgets(
        'exports certificate public key on $version at $width without metadata',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 1000);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          final api = PivCertificateApi(
            algorithm: oid,
            bits: bits,
            serialNumberHex: '0123456789ABCDEF0123456789ABCDEF01234567',
          );
          RustLib.initMock(api: api);
          addTearDown(RustLib.dispose);
          final controller = _TestPivController()
            ..polled = true
            ..certificates[0x9A] = api.certificate
            ..certificateBytes[0x9A] = api.certificate.bytes;
          _setFirmware(controller, version);
          Get.put<PivController>(controller);

          await tester.pumpWidget(_app());
          await tester.pumpAndSettle();
          expect(find.text(label), findsOneWidget);
          expect(
            find.descendant(
              of: _slotItem('9A'),
              matching: find.text('Certificate present'),
            ),
            findsOneWidget,
          );
          expect(find.text('Certificate only'), findsNothing);
          expect(controller.slots, isEmpty);

          tester.widget<PivSlotListItem>(_slotItem('9A')).onTap();
          await tester.pumpAndSettle();
          expect(
            find.text(S.current.pivExportCertificate).hitTestable(),
            findsOneWidget,
          );
          await tester.ensureVisible(find.text(S.current.pivCertificateInfo));
          await tester.tap(find.text(S.current.pivCertificateInfo));
          await tester.pumpAndSettle();
          expect(
            find.text('6495562832581790663061892574634853316331521383'),
            findsOneWidget,
          );
          expect(find.text('Export Public Key'), findsOneWidget);
          expect(find.text('Sign Message'), findsNothing);
          expect(find.text('Download Attestation'), findsNothing);
          final exportButton = tester.widget<PivButton>(
            find.ancestor(
              of: find.text('Export Public Key'),
              matching: find.byType(PivButton),
            ),
          );
          exportButton.onPressed!();
          await tester.pumpAndSettle();
          expect(find.text('DER'), findsOneWidget);
          expect(find.text('PEM'), findsOneWidget);
          expect(
            controller.publicKeyDerForSlot(0x9A),
            api.certificate.subjectPublicKeyInfo,
          );
          expect(controller.detailsLoadCount, 1);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  // Expectations deliberately do not use controller capability getters.
  for (final (version, modern, extensions) in [
    ('1.6.2', false, false),
    ('2.0.1', false, true),
    ('3.0.3', false, true),
    ('3.1.0-28-gd2820836', true, true),
    ('3.1.0', true, true),
    ('3.1.1', true, true),
  ]) {
    for (final width in [390.0, 1440.0]) {
      testWidgets(
        'PIV $version exposes compatible actions and algorithms at $width',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 1000);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          final controller = _TestPivController()
            ..polled = true
            ..slots[0x9A] = _slot(0x9A, AlgorithmType.eccp256);
          _setFirmware(controller, version);
          Get.put<PivController>(controller);
          await tester.pumpWidget(_app(theme: AppTheme.lightTheme));
          await tester.pumpAndSettle();

          expect(
            find.text(S.current.pivManagementKeyAuthentication),
            modern ? findsOneWidget : findsNothing,
          );
          expect(find.text(S.current.pivSetPinPukRetries), findsNothing);
          if (modern) {
            await tester.tap(find.byTooltip(S.current.pivAdvanced));
            await tester.pumpAndSettle();
            expect(
              find.text(S.current.pivSetPinPukRetries).hitTestable(),
              findsOneWidget,
            );
            await tester.tapAt(const Offset(10, 400));
            await tester.pumpAndSettle();
          }
          await tester.ensureVisible(_slotItem('9A'));
          await tester.tap(_slotItem('9A'));
          await tester.pumpAndSettle();
          if (width == 1440) {
            await tester.tap(find.text(S.current.pivOpenSlot));
            await tester.pumpAndSettle();
          }
          expect(
            find.text(S.current.pivClearSlot),
            modern ? findsOneWidget : findsNothing,
          );
          expect(
            find.text(S.current.pivGenerateKey),
            modern ? findsOneWidget : findsNothing,
          );
          await tester.ensureVisible(find.text(S.current.pivSelfSign));
          await tester.tap(find.text(S.current.pivSelfSign));
          await tester.pumpAndSettle();

          expect(_inputField('PIN'), findsNothing);
          expect(_inputField(S.current.pivManagementKey), findsNothing);
          final dropdown = find.byWidgetPredicate(
            (widget) => widget is DropdownButton<AlgorithmType>,
          );
          final expected = [
            AlgorithmType.eccp256,
            AlgorithmType.eccp384,
            if (modern) AlgorithmType.eccp521,
            if (extensions) ...[
              AlgorithmType.secp256k1,
              AlgorithmType.sm2,
              AlgorithmType.ed25519,
            ],
            if (modern) AlgorithmType.mldsa65,
            AlgorithmType.rsa2048,
            if (extensions) ...[AlgorithmType.rsa3072, AlgorithmType.rsa4096],
          ];
          expect(
            tester
                .widget<DropdownButton<AlgorithmType>>(dropdown)
                .items!
                .map((item) => item.value),
            unorderedEquals(expected),
          );
          await tester.ensureVisible(dropdown);
          await tester.pumpAndSettle();
          await tester.tap(dropdown);
          await tester.pumpAndSettle();
          expect(find.text(AlgorithmType.rsa2048.label), findsWidgets);
          expect(
            find.text(AlgorithmType.mldsa65.label),
            modern ? findsWidgets : findsNothing,
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }

  testWidgets('PIV updates firmware actions without recreating the page', (
    tester,
  ) async {
    final controller = _TestPivController()..polled = true;
    _setFirmware(controller, '3.1.1');
    Get.put<PivController>(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    for (final (version, modern) in [
      ('3.1.1', true),
      ('1.6.2', false),
      ('3.0.3', false),
      ('3.1.1', true),
    ]) {
      _setFirmware(controller, version);
      controller.update();
      await tester.pumpAndSettle();
      expect(
        find.text(S.current.pivManagementKeyAuthentication),
        modern ? findsOneWidget : findsNothing,
        reason: version,
      );
      expect(
        find.byTooltip(S.current.pivAdvanced),
        modern ? findsOneWidget : findsNothing,
        reason: version,
      );
      expect(tester.takeException(), isNull);
    }
  });

  for (final platform in [
    TargetPlatform.iOS,
    TargetPlatform.android,
    TargetPlatform.windows,
    TargetPlatform.linux,
    TargetPlatform.macOS,
  ]) {
    testWidgets('macOS login visibility on $platform', (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = _TestPivController()..polled = true;
      _setFirmware(controller, '4.0.0');
      Get.put<PivController>(controller);
      for (final width in [390.0, 1280.0]) {
        tester.view.physicalSize = Size(width, 844);
        await tester.pumpWidget(_app(theme: AppTheme.lightTheme));
        await tester.pumpAndSettle();
        expect(find.byType(PivSlotListItem), findsNWidgets(4));
        expect(
          find.text(S.current.pivMacSetupTitle),
          platform == TargetPlatform.macOS ? findsOneWidget : findsNothing,
          reason: 'Window width: $width',
        );
      }
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('Mac login stays in the toolbar while editing credentials', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = _TestPivController()..polled = true;
    _setFirmware(controller, '4.0.0');
    Get.put<PivController>(controller);
    final login = find.text("Set up macOS login");
    for (final width in [800.0, 1440.0]) {
      tester.view.physicalSize = Size(width, 600);
      await tester.pumpWidget(_app(theme: AppTheme.lightTheme));
      await tester.pumpAndSettle();
      expect(login.hitTestable(), findsOneWidget);
      final toolbarPosition = tester.getCenter(login);
      for (final label in [
        S.current.changePin,
        S.current.pivChangeManagementKey,
      ]) {
        final button = find.widgetWithText(TextButton, label);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        expect(button.hitTestable(), findsOneWidget);
        expect(tester.getSize(button).width, lessThan(300));
        expect(tester.getCenter(login), toolbarPosition);
      }
    }
    await tester.tap(login);
    await tester.pumpAndSettle();
    expect(find.text(S.current.pivMacSetupIntro), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('blocked PUK aligns with the change PIN label on resize', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = _TestPivController()
      ..polled = true
      ..legacyPinRetriesRemaining = 3
      ..pukInfo = _slot(0x81, AlgorithmType.pin);
    Get.put<PivController>(controller);
    await tester.pumpWidget(_app(theme: AppTheme.lightTheme));
    for (final width in [390.0, 1920.0]) {
      tester.view.physicalSize = Size(width, 1000);
      await tester.pumpAndSettle();
      final action = find.text(S.current.changePin);
      final status = find.text(S.current.pivStatusBlocked);
      expect(
        tester.getTopLeft(status).dx,
        closeTo(tester.getTopLeft(action).dx, 0.5),
      );
      expect(find.text(S.current.pivChangePUK), findsNothing);
    }
  });

  testWidgets('PIV surfaces fit desktop and mobile with the app theme', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = _TestPivController()
      ..polled = true
      ..functionSetVersion = FunctionSetVersion.v5
      ..extendedRetiredSlots = true
      ..firmwareVersion = const FirmwareVersion(3, 1, 0)
      ..slots[0x9C] = _slot(0x9C, AlgorithmType.rsa3072);
    Get.put<PivController>(controller);
    for (final size in [const Size(1440, 1000), const Size(390, 844)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(_app(theme: AppTheme.lightTheme));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      tester.widget<PivSlotListItem>(_slotItem('9C')).onTap();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(S.current.pivSignFile).hitTestable(), findsOneWidget);
      await tester.ensureVisible(find.text('Sign Message'));
      expect(find.text('Sign Message').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip(S.current.close));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('waits for a card without polling on page open', (tester) async {
    final controller = _TestPivController();
    Get.put<PivController>(controller);

    await tester.pumpWidget(_app());
    await tester.pump();

    expect(controller.refreshCount, 0);
    expect(find.byType(PollCanoKeyScreen), findsOneWidget);
    expect(
      find.text('Please read your CanoKey by clicking the refresh button'),
      findsNothing,
    );
    expect(find.byTooltip('PIV Algorithm IDs'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await Get.delete<PivController>(force: true);
  });

  testWidgets(
    'pending key change continues in the same form and survives dialog close',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = _TestPivController()
        ..polled = true
        ..pinOnlyMode = true
        ..keyChangeResult = PivManagementKeyChangeResult.outcomeUnknown;
      _setFirmware(controller, '3.1.1');
      Get.put<PivController>(controller);
      await tester.pumpWidget(GlobalLoaderOverlay(child: _app()));
      await tester.pumpAndSettle();
      tester
          .widget<PivPinManagementCard>(find.byType(PivPinManagementCard))
          .onChangeManagementKey();
      await tester.pumpAndSettle();
      Finder field(String label) => find.ancestor(
        of: find.byWidgetPredicate(
          (widget) =>
              widget is TextField && widget.decoration?.labelText == label,
        ),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(field('PIN'), '123456');
      await tester.enterText(field(S.current.pivNewManagementKey), '02' * 24);
      await tester.ensureVisible(find.text(S.current.save));
      await tester.tap(find.text(S.current.save));
      await tester.pumpAndSettle();
      expect(controller.keyChanges, 1);
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: field(S.current.pivNewManagementKey),
                matching: find.byType(TextField),
              ),
            )
            .readOnly,
        isTrue,
      );
      expect(
        tester
            .widget<TextFormField>(field(S.current.pivOldManagementKey))
            .controller!
            .text,
        '01' * 24,
      );
      expect(
        find.text(S.current.pivManagementKeyChangeOutcomeUnknown),
        findsWidgets,
      );
      expect(find.text(S.current.pivManualManagementKey), findsNothing);
      expect(
        _actionButton(tester, S.current.pivRandomManagementKey).onPressed,
        isNull,
      );
      // Close without losing the continuation, then reopen from the pending
      // page even though its old card data has been marked stale.
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.byType(PollCanoKeyScreen), findsNothing);
      final continueButton = find.widgetWithText(
        FilledButton,
        S.current.pivContinueManagementKeyChange,
      );
      await tester.tap(continueButton);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(field(S.current.pivNewManagementKey))
            .controller!
            .text,
        '02' * 24,
      );
      expect(
        tester.widget<TextFormField>(field('PIN')).controller!.text,
        isEmpty,
      );
      await tester.enterText(field('PIN'), '123456');
      final dialogContinue = find.descendant(
        of: find.byType(Dialog),
        matching: continueButton,
      );
      await tester.ensureVisible(dialogContinue);
      await tester.tap(dialogContinue);
      await tester.pumpAndSettle();
      expect(controller.keyChanges, 1);
      expect(controller.continuationPins, ['123456']);
      expect(find.byType(TextFormField), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (width, usePinOnly) in [
    for (final width in [390.0, 1440.0])
      for (final usePinOnly in [true, false]) (width, usePinOnly),
  ]) {
    testWidgets(
      'manual key transition authenticates using selected mode $usePinOnly at $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final controller = _TestPivController()
          ..polled = true
          ..pinOnlyMode = true;
        _setFirmware(controller, '3.1.1');
        Get.put<PivController>(controller);
        await tester.pumpWidget(GlobalLoaderOverlay(child: _app()));
        await tester.pumpAndSettle();
        expect(find.text(S.current.pivChangePUK), findsNothing);
        expect(find.text(S.current.pivSetPinPukRetries), findsNothing);
        final changeAuthentication = find.descendant(
          of: find.byType(PivPinManagementCard),
          matching: find.text(S.current.change),
        );
        await tester.ensureVisible(changeAuthentication);
        await tester.pumpAndSettle();
        await tester.ensureVisible(changeAuthentication);
        await tester.pumpAndSettle();
        await tester.tap(changeAuthentication);
        await tester.pumpAndSettle();

        Finder field(String label) => find.ancestor(
          of: find.byWidgetPredicate(
            (widget) =>
                widget is TextField && widget.decoration?.labelText == label,
          ),
          matching: find.byType(TextFormField),
        );
        expect(field('PIN'), findsOneWidget);
        expect(field(S.current.pivOldManagementKey), findsNothing);
        await tester.enterText(field('PIN'), 'bad');
        await tester.tap(find.text(S.current.pivManualManagementKey));
        await tester.pumpAndSettle();
        expect(field('PIN'), findsNothing);
        expect(field(S.current.pivOldManagementKey), findsOneWidget);
        await tester.enterText(field(S.current.pivOldManagementKey), 'bad');
        if (usePinOnly) {
          await tester.tap(find.text(S.current.pivPinProtectedKeyOnCard).last);
          await tester.pumpAndSettle();
          expect(field(S.current.pivOldManagementKey), findsNothing);
          await tester.enterText(field('PIN'), '123456');
        } else {
          await tester.enterText(
            field(S.current.pivOldManagementKey),
            '01' * 24,
          );
        }
        await tester.enterText(field(S.current.pivNewManagementKey), '02' * 24);
        await tester.ensureVisible(find.text(S.current.disable));
        await tester.tap(find.text(S.current.disable));
        await tester.pumpAndSettle();
        expect(controller.disablePinOnlyArguments, [
          usePinOnly ? '123456' : '',
          usePinOnly ? '' : '01' * 24,
          '02' * 24,
          usePinOnly,
        ]);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('legacy PIN-only cards retain recovery while PUK is usable', (
    tester,
  ) async {
    final controller = _TestPivController()
      ..polled = true
      ..pinOnlyMode = true
      ..pinInfo = SlotInfo(
        0x80,
        AlgorithmType.pin,
        PinPolicy.once,
        TouchPolicy.never,
        Origin.generated,
        const [],
        false,
        3,
        0,
      )
      ..pukInfo = SlotInfo(
        0x81,
        AlgorithmType.pin,
        PinPolicy.once,
        TouchPolicy.never,
        Origin.generated,
        const [],
        false,
        3,
        3,
      );
    Get.put<PivController>(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(find.text(S.current.pivUnblockPin).hitTestable(), findsOneWidget);
    expect(find.text(S.current.changePin), findsNothing);
    expect(find.text(S.current.pivChangePUK), findsNothing);
    expect(find.text(S.current.pivSetPinPukRetries), findsNothing);

    controller.pukInfo = SlotInfo(
      0x81,
      AlgorithmType.pin,
      PinPolicy.once,
      TouchPolicy.never,
      Origin.generated,
      const [],
      false,
      3,
      0,
    );
    controller.update();
    await tester.pumpAndSettle();
    expect(find.text(S.current.pivUnblockPin), findsNothing);
  });

  testWidgets('does not expose X25519 shared-secret derivation', (
    tester,
  ) async {
    final controller = _TestPivController()
      ..polled = true
      ..slots[0x9D] = _slot(0x9D, AlgorithmType.x25519);
    Get.put<PivController>(controller);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    tester.widget<PivSlotListItem>(_slotItem('9D')).onTap();
    await tester.pumpAndSettle();

    expect(find.text('Derive Secret'), findsNothing);
    expect(find.text('Export Public Key'), findsOneWidget);
  });

  testWidgets(
    'empty desktop slot offers compact direct choices and a close action',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1538, 1078);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = _TestPivController()..polled = true;
      Get.put<PivController>(controller);

      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.current.pivOpenSlot));
      await tester.pumpAndSettle();
      final choices = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(ListTile),
      );
      expect(choices, findsWidgets);
      expect(tester.getSize(choices.first).width, lessThan(460));
      expect(find.text(S.current.pivImport).hitTestable(), findsOneWidget);
      expect(find.text(S.current.pivGenerateCsr).hitTestable(), findsOneWidget);
      expect(find.text(S.current.pivSelfSign).hitTestable(), findsOneWidget);

      expect(find.byTooltip(S.current.close), findsOneWidget);
      expect(find.byType(Dialog), findsOneWidget);

      await tester.tap(find.byTooltip(S.current.close));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsNothing);
    },
  );

  testWidgets('slot actions expose a scrollable key operations section', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 480);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final controller = _TestPivController()
      ..polled = true
      ..functionSetVersion = FunctionSetVersion.v5
      ..extendedRetiredSlots = true
      ..slots[0x9C] = _slot(0x9C, AlgorithmType.eccp256);
    Get.put<PivController>(controller);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    tester.widget<PivSlotListItem>(_slotItem('9C')).onTap();
    await tester.pumpAndSettle();

    expect(find.text('Key operations'), findsOneWidget);

    final dialog = find.byType(Dialog);
    final scrollbarFinder = find.descendant(
      of: dialog,
      matching: find.byType(Scrollbar),
    );
    expect(scrollbarFinder, findsOneWidget);

    final scrollbar = tester.widget<Scrollbar>(scrollbarFinder);
    expect(scrollbar.controller!.position.maxScrollExtent, greaterThan(0));

    final scrollView = find.descendant(
      of: dialog,
      matching: find.byType(SingleChildScrollView),
    );
    await tester.drag(scrollView, const Offset(0, -160));
    await tester.pumpAndSettle();

    expect(scrollbar.controller!.position.pixels, greaterThan(0));
    expect(find.byTooltip(S.current.close), findsOneWidget);
  });

  testWidgets('slot action groups flow into columns on wide layouts', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(2000, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final controller = _TestPivController()
      ..polled = true
      ..functionSetVersion = FunctionSetVersion.v5
      ..extendedRetiredSlots = true
      ..slots[0x9C] = _slot(0x9C, AlgorithmType.eccp256);
    Get.put<PivController>(controller);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    tester.widget<PivSlotListItem>(_slotItem('9C')).onTap();
    await tester.pumpAndSettle();

    final provisioningTop = tester.getTopLeft(find.text('Provisioning')).dy;
    final exportTop = tester.getTopLeft(find.text('Export')).dy;
    final operationsTop = tester.getTopLeft(find.text('Key operations')).dy;

    expect(exportTop, provisioningTop);
    expect(operationsTop, provisioningTop);
    Finder action(String label) =>
        find.ancestor(of: find.text(label), matching: find.byType(PivButton));
    final buttons = [
      'Generate CSR',
      'Export Public Key',
      'Sign Message',
      'Clear Slot',
    ].map(action).toList();
    final firstTop = tester.getTopLeft(buttons.first).dy;
    final firstHeight = tester.getSize(buttons.first).height;
    for (final button in buttons) {
      expect(tester.getTopLeft(button).dy, firstTop);
      expect(tester.getSize(button).height, firstHeight);
    }
    expect(
      tester.getSize(action('Generate CSR')),
      tester.getSize(action('Self-sign')),
    );
    expect(
      tester.getSize(action('Export Public Key')),
      tester.getSize(action('Download Attestation')),
    );
    expect(
      tester.getSize(action('Sign Message')),
      tester.getSize(action('Verify File')),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('offers message signing without immediate verification', (
    tester,
  ) async {
    final controller = _TestPivController()
      ..polled = true
      ..slots[0x9C] = _slot(0x9C, AlgorithmType.eccp256);
    Get.put<PivController>(controller);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    tester.widget<PivSlotListItem>(_slotItem('9C')).onTap();
    await tester.pumpAndSettle();

    expect(find.text('Sign Message'), findsOneWidget);
    expect(find.text('Sign File'), findsOneWidget);
    expect(find.text('Sign / Verify'), findsNothing);
  });

  for (final file in [false, true]) {
    testWidgets(
      '${file ? "file" : "message"} signing keeps the device PIN error in the form',
      (tester) async {
        final client = _PinFailureClient();
        await _openSigningDialog(
          tester,
          _TestPivController(client: client),
          file: file,
        );
        final s = S.current;
        if (file) {
          final picker = FilePickerPlatform.instance;
          addTearDown(() => FilePickerPlatform.instance = picker);
          FilePickerPlatform.instance = _SigningFilePicker();
          await _tapDialog(tester, s.select);
          expect(find.text('example.txt'), findsOneWidget);
        }
        await tester.enterText(_inputField('PIN'), '123456');
        await _tapDialog(tester, s.pivSign);
        expect(
          find.descendant(
            of: _inputField('PIN'),
            matching: find.text(s.pinRetries(2)),
          ),
          findsOneWidget,
        );
        expect(
          find.text(file ? s.pivFileSigningFailed : s.pivMessageSigningFailed),
          findsNothing,
        );
        expect(client.verifications, 1);
        await tester.enterText(_inputField('PIN'), '654321');
        await tester.pumpAndSettle();
        expect(find.text(s.pinRetries(2)), findsNothing);
        expect(client.verifications, 1);
        await _tapDialog(tester, s.cancel);
      },
    );
  }

  testWidgets('failed file replacement cannot sign the previous file', (
    tester,
  ) async {
    final picker = FilePickerPlatform.instance;
    addTearDown(() => FilePickerPlatform.instance = picker);
    final selection = _SigningFilePicker();
    FilePickerPlatform.instance = selection;
    final client = _PinFailureClient();
    await _openSigningDialog(
      tester,
      _TestPivController(client: client),
      file: true,
    );
    final s = S.current;
    await _tapDialog(tester, s.select);
    expect(find.text('example.txt'), findsOneWidget);
    selection.failRead = true;
    await _tapDialog(tester, s.select);
    expect(find.text(s.pivFileReadFailed), findsOneWidget);
    expect(find.text(s.pivNoFileSelected), findsOneWidget);
    await tester.enterText(_inputField('PIN'), '123456');
    await _tapDialog(tester, s.pivSign);
    expect(client.verifications, 0);
    await tester.pump(const Duration(seconds: 3));
    await _tapDialog(tester, s.cancel);
  });

  testWidgets(
    'message signature copies the full hex result without signing again',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 720);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final controller = _SignedMessageController();
      await _openSigningDialog(tester, controller);
      final s = S.current;
      final copy = _inDialog(find.byTooltip(s.copy));
      expect(copy, findsNothing);
      await tester.enterText(_inputField('PIN'), '123456');
      await _tapDialog(tester, s.pivSign);
      final signature = _inDialog(find.byType(SelectableText));
      final result = tester.widget<SelectableText>(signature);
      final expected = '0001abff' * 128;
      expect(result.data, expected);
      expect(result.style?.fontFamily, ConsoleStyle.mono);
      final before = tester.getTopLeft(signature).dy;
      await tester.dragFrom(
        tester.getTopLeft(signature) + const Offset(20, 90),
        const Offset(0, -60),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(signature).dy, lessThan(before));

      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(copied, expected);
      expect(find.text(s.copied), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.enterText(_inputField(s.pivMessage), 'different message');
      await tester.pumpAndSettle();
      expect(copy, findsNothing);
      expect(signature, findsNothing);
      expect(controller.signCount, 1);
      await _tapDialog(tester, s.cancel);
    },
  );

  testWidgets('message signing dialog suspends page NFC refresh', (
    tester,
  ) async {
    SmartCard.nfcState = NfcState.idle;
    final controller = _TestPivController()
      ..polled = true
      ..slots[0x9C] = _slot(0x9C, AlgorithmType.eccp256);
    Get.put<PivController>(controller);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    tester.widget<PivSlotListItem>(_slotItem('9C')).onTap();
    await tester.pumpAndSettle();
    expect(SmartCard.nfcState, NfcState.input);

    await tester.ensureVisible(find.text('Sign Message'));
    await tester.tap(find.text('Sign Message'));
    await tester.pumpAndSettle();
    expect(find.text('Sign Message'), findsOneWidget);
    expect(SmartCard.nfcState, NfcState.input);

    final pinField = tester.widget<EditableText>(
      find.descendant(
        of: _inputField('PIN'),
        matching: find.byType(EditableText),
      ),
    );
    expect(pinField.autofocus, isFalse);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(SmartCard.nfcState, NfcState.idle);
  });

  for (final scenario in [
    (slot: '9A', algorithm: AlgorithmType.mldsa87, keyUsage: 1),
    (slot: '9A', algorithm: AlgorithmType.eccp256, keyUsage: 1),
    (slot: '9A', algorithm: AlgorithmType.rsa2048, keyUsage: 1),
    (slot: '9D', algorithm: AlgorithmType.eccp256, keyUsage: 16),
    (slot: '9D', algorithm: AlgorithmType.rsa2048, keyUsage: 4),
  ]) {
    testWidgets(
      'self-sign ${scenario.slot} ${scenario.algorithm.name} forwards its profile and shows a concise result',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final otherSlot = scenario.slot == '9A' ? '9D' : '9A';
        final otherId = int.parse(otherSlot, radix: 16);
        final existingOtherKey = _slot(otherId, AlgorithmType.eccp256);
        final controller = _TestPivController()
          ..polled = true
          ..selfSignResult = Uint8List.fromList([0x30, 0x00])
          ..slots[otherId] = existingOtherKey;
        final exportOnly = scenario.algorithm == AlgorithmType.mldsa87;
        if (exportOnly) {
          _setFirmware(controller, '4.0.0');
          controller.slots[0x9A] = _slot(0x9A, AlgorithmType.ed448);
          controller.algorithmExtensionConfig =
              PivAlgorithmExtensionConfig.decode([
                1,
                0xe0,
                5,
                0x16,
                0xe1,
                0x53,
                0x15,
                0x54,
                0xe3,
                0xe6,
                0xe2,
                0xe5,
                0xe8,
                0xe9,
                0xe4,
                0xe7,
              ]);
        }
        Get.put<PivController>(controller);
        await tester.pumpWidget(GlobalLoaderOverlay(child: _app()));
        await tester.pumpAndSettle();
        tester.widget<PivSlotListItem>(_slotItem(scenario.slot)).onTap();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Self-sign'));
        await tester.pumpAndSettle();
        Finder credential(String label) => find.byWidgetPredicate(
          (widget) =>
              widget is TextField && widget.decoration?.labelText == label,
        );
        if (exportOnly) {
          final dropdown = tester.widget<DropdownButton<AlgorithmType>>(
            find.byType(DropdownButton<AlgorithmType>),
          );
          expect(
            dropdown.items!.map((item) => item.value),
            containsAll([AlgorithmType.ed448, AlgorithmType.mldsa87]),
          );
        }
        tester
            .widget<DropdownButtonFormField<AlgorithmType>>(
              find.byType(DropdownButtonFormField<AlgorithmType>),
            )
            .onChanged!(scenario.algorithm);
        tester
            .widget<DropdownButtonFormField<PinPolicy>>(
              find.byType(DropdownButtonFormField<PinPolicy>),
            )
            .onChanged!(PinPolicy.once);
        tester
            .widget<DropdownButtonFormField<TouchPolicy>>(
              find.byType(DropdownButtonFormField<TouchPolicy>),
            )
            .onChanged!(TouchPolicy.always);
        await tester.pumpAndSettle();
        if (exportOnly) {
          expect(find.text(S.current.pivSigningLimit), findsOneWidget);
        }
        await tester.tap(find.text(S.current.next));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.text(S.current.pivCertificateExtensions),
        );
        await tester.tap(find.text(S.current.pivCertificateExtensions));
        await tester.pumpAndSettle();
        expect(find.text(S.current.pivMacOsApply), findsNothing);
        expect(find.text(S.current.pivMacOsOtherSlot), findsNothing);
        final usage = {
          1: S.current.pivUsageDigitalSignature,
          4: S.current.pivUsageKeyEncipherment,
          16: S.current.pivUsageKeyAgreement,
        }[scenario.keyUsage]!;
        await tester.ensureVisible(find.text(usage));
        await tester.tap(find.text(usage));
        if (scenario.slot == '9A') {
          await tester.ensureVisible(find.text(S.current.pivUsageClientAuth));
          await tester.tap(find.text(S.current.pivUsageClientAuth));
        }
        await tester.ensureVisible(find.text(S.current.pivEndEntityConstraint));
        await tester.tap(find.text(S.current.pivEndEntityConstraint));
        await tester.pumpAndSettle();
        await tester.tap(find.text(S.current.back));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<DropdownButton<AlgorithmType>>(
                find.byType(DropdownButton<AlgorithmType>),
              )
              .value,
          scenario.algorithm,
        );
        expect(
          tester
              .widget<DropdownButton<PinPolicy>>(
                find.byType(DropdownButton<PinPolicy>),
              )
              .value,
          PinPolicy.once,
        );
        expect(
          tester
              .widget<DropdownButton<TouchPolicy>>(
                find.byType(DropdownButton<TouchPolicy>),
              )
              .value,
          TouchPolicy.always,
        );
        await tester.tap(find.text(S.current.next));
        await tester.pumpAndSettle();
        for (final entry in {
          S.current.pivCommonName: 'My Mac',
          S.current.pivDnsSans: 'example.com',
          S.current.pivValidityDays: '730',
        }.entries) {
          final field = find.byWidgetPredicate(
            (w) => w is TextField && w.decoration?.labelText == entry.key,
          );
          await tester.ensureVisible(field);
          await tester.enterText(field, entry.value);
        }
        await tester.tap(find.text(S.current.next));
        await tester.pumpAndSettle();
        await tester.enterText(credential('PIN'), '123456');
        await tester.enterText(
          credential(S.current.pivManagementKey),
          '010203040506070801020304050607080102030405060708',
        );
        await tester.tap(find.text(S.current.pivCreateCertificate).last);
        await tester.pumpAndSettle();
        expect(controller.selfSignArguments, isNull);
        expect(find.text(S.current.pivWriteKeyWarning), findsWidgets);
        await tester.tap(find.text(S.current.pivReplaceKey));
        await tester.pumpAndSettle();
        expect(controller.selfSignArguments, {
          'slot': scenario.slot,
          'algorithm': scenario.algorithm,
          'pinPolicy': PinPolicy.once,
          'touchPolicy': TouchPolicy.always,
          'subject': {'CN': 'My Mac'},
          'sans': ['example.com'],
          'validityDays': 730,
          'keyUsage': scenario.keyUsage,
          'keyUsageCritical': true,
          'extendedKeyUsage': scenario.slot == '9A'
              ? ['1.3.6.1.5.5.7.3.2']
              : <String>[],
          'includeBasicConstraints': true,
        });
        expect(find.text(S.current.pivCertificateCreated), findsOneWidget);
        expect(
          find.text(S.current.pivCertificateWritten(scenario.slot)),
          exportOnly ? findsNothing : findsOneWidget,
        );
        if (exportOnly) {
          expect(find.text(S.current.pivCertificateExportOnly), findsOneWidget);
          expect(find.text(S.current.pivSavePem), findsOneWidget);
        }
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(OutlinedButton),
          ),
          findsNothing,
        );
        expect(controller.slots[otherId], same(existingOtherKey));
        expect(_inputField(S.current.pivCommonName), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('uses consistent neutral styling for provisioning actions', (
    tester,
  ) async {
    final controller = _TestPivController()
      ..polled = true
      ..slots[0x9A] = _slot(0x9A, AlgorithmType.eccp256);
    Get.put<PivController>(controller);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    tester.widget<PivSlotListItem>(_slotItem('9A')).onTap();
    await tester.pumpAndSettle();

    for (final label in ['Generate CSR', 'Self-sign', 'Import']) {
      expect(
        tester
            .widget<PivButton>(
              find.ancestor(
                of: find.text(label),
                matching: find.byType(PivButton),
              ),
            )
            .primary,
        isFalse,
      );
    }
  });

  testWidgets(
    'keeps import available as a secondary action for a certificate-only slot',
    (tester) async {
      final controller = _TestPivController()
        ..polled = true
        ..certificateBytes[0x9A] = Uint8List.fromList([1]);
      Get.put<PivController>(controller);

      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      tester.widget<PivSlotListItem>(_slotItem('9A')).onTap();
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<PivButton>(
              find.ancestor(
                of: find.text('Import'),
                matching: find.byType(PivButton),
              ),
            )
            .primary,
        isFalse,
      );
    },
  );

  testWidgets('loads a certificate-only v5 slot when details are opened', (
    tester,
  ) async {
    final controller = _TestPivController()
      ..polled = true
      ..functionSetVersion = FunctionSetVersion.v5
      ..certificateSlots.add(0x9A);
    Get.put<PivController>(controller);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    final item = tester.widget<PivSlotListItem>(_slotItem('9A'));
    expect(item.hasCertificate, isTrue);
    expect(controller.certificateBytes, isEmpty);

    item.onTap();
    await tester.pumpAndSettle();

    expect(controller.detailsLoadCount, 1);
    expect(controller.certificateBytes[0x9A], isNotNull);
    expect(find.text('Export Certificate'), findsOneWidget);
  });

  testWidgets('limits ML-KEM slots to compatible management actions', (
    tester,
  ) async {
    final controller = _TestPivController()
      ..polled = true
      ..functionSetVersion = FunctionSetVersion.v5
      ..extendedRetiredSlots = true
      ..slots[0x9D] = _slot(0x9D, AlgorithmType.mlkem768);
    Get.put<PivController>(controller);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    tester.widget<PivSlotListItem>(_slotItem('9D')).onTap();
    await tester.pumpAndSettle();

    expect(find.text('Generate Key'), findsOneWidget);
    expect(find.text('Export Public Key'), findsOneWidget);
    expect(find.text('Generate CSR'), findsNothing);
    expect(find.text('Self-sign'), findsNothing);
    expect(find.text('Sign Message'), findsNothing);
    expect(find.text('Download Attestation'), findsNothing);
  });

  testWidgets(
    'disabled 4.0 extensions still show occupied slots and validate IDs',
    (tester) async {
      final controller = _TestPivController()
        ..polled = true
        ..pinOnlyMode = true
        ..extendedRetiredSlots = true
        ..functionSetVersion = FunctionSetVersion.v5
        ..firmwareVersion = const FirmwareVersion(4, 0, 0)
        ..algorithmExtensionConfig = PivAlgorithmExtensionConfig.decode([
          0,
          0xe0,
          5,
          0x16,
          0xe1,
          0x53,
          0x15,
          0x54,
          0xe3,
          0xe6,
          0xe2,
          0xe5,
          0xe8,
          0xe9,
          0xe4,
          0xe7,
        ])
        ..slots[0x9C] = _slot(0x9C, AlgorithmType.mldsa65);
      Get.put<PivController>(controller);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      tester.widget<PivSlotListItem>(_slotItem('9C')).onTap();
      await tester.pumpAndSettle();
      expect(find.textContaining('ML-DSA-65'), findsWidgets);
      expect(find.text(S.current.pivSignMessage), findsNothing);
      await tester.tap(find.byTooltip(S.current.close));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip(S.current.pivAdvanced));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.current.pivAlgorithmIds));
      await tester.pumpAndSettle();
      await tester.enterText(_inputField('PIN'), '123456');
      await tester.enterText(_inputField('ED25519'), '232'); // Ed448
      await tester.enterText(_inputField('RSA3072'), '3'); // reserved
      await tester.tap(find.text(S.current.save));
      await tester.pumpAndSettle();
      expect(find.text(S.current.pivInvalidAlgorithmId), findsNWidgets(3));
    },
  );

  for (final (slot, enabled) in [('9D', true), ('9A', true), ('9C', false)]) {
    testWidgets('4.0 Generate Key in $slot with extensions enabled=$enabled', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = _TestPivController()
        ..polled = true
        ..functionSetVersion = FunctionSetVersion.v5
        ..firmwareVersion = const FirmwareVersion(4, 0, 0)
        ..algorithmExtensionConfig = PivAlgorithmExtensionConfig.decode([
          enabled ? 1 : 0,
          0xe0,
          5,
          0x16,
          0xe1,
          0x53,
          0x15,
          0x54,
          0xe3,
          0xe6,
          0xe2,
          0xe5,
          0xe8,
          0xe9,
          0xe4,
          0xe7,
        ])
        ..slots[0x9D] = _slot(0x9D, AlgorithmType.mlkem512);
      Get.put<PivController>(controller);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      tester.widget<PivSlotListItem>(_slotItem(slot)).onTap();
      await tester.pumpAndSettle();
      if (slot == '9D') {
        expect(find.text(S.current.pivDecapsulateFile), findsOneWidget);
        expect(find.text(S.current.pivSignMessage), findsNothing);
      }
      await tester.ensureVisible(find.text(S.current.pivGenerateKey));
      await tester.tap(find.text(S.current.pivGenerateKey));
      await tester.pumpAndSettle();
      final dropdown = tester.widget<DropdownButton<AlgorithmType>>(
        find.byType(DropdownButton<AlgorithmType>),
      );
      expect(
        dropdown.items!.map((item) => item.value),
        unorderedEquals([
          AlgorithmType.eccp256,
          AlgorithmType.eccp384,
          AlgorithmType.rsa2048,
          if (enabled) ...[
            AlgorithmType.rsa3072,
            AlgorithmType.rsa4096,
            AlgorithmType.eccp521,
            AlgorithmType.secp256k1,
            AlgorithmType.sm2,
            AlgorithmType.ed25519,
            AlgorithmType.ed448,
            AlgorithmType.x25519,
            AlgorithmType.x448,
            AlgorithmType.mldsa44,
            AlgorithmType.mldsa65,
            AlgorithmType.mldsa87,
            AlgorithmType.mlkem512,
            AlgorithmType.mlkem768,
            AlgorithmType.mlkem1024,
          ],
        ]),
      );
      expect(_inputField(S.current.pivManagementKey), findsNothing);
      if (slot == '9D') {
        expect(dropdown.value, AlgorithmType.x25519);
        await tester.tap(find.byType(DropdownButton<AlgorithmType>));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView).last, const Offset(0, -480));
        await tester.pumpAndSettle();
        final choice = find.text(AlgorithmType.mlkem1024.label).last;
        await tester.ensureVisible(choice);
        await tester.pumpAndSettle();
        await tester.tap(choice);
        await tester.pumpAndSettle();
        expect(find.text(S.current.pivKemHint), findsOneWidget);
        await tester.tap(find.text(S.current.next));
        await tester.pumpAndSettle();
        expect(
          find.textContaining(AlgorithmType.mlkem1024.label),
          findsOneWidget,
        );
        expect(_inputField(S.current.pivManagementKey), findsOneWidget);
      }
      if (!enabled) {
        expect(find.text(S.current.pivNoExtensions), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }

  testWidgets(
    'offers ML-DSA self-signing and attestation but not standalone generation',
    (tester) async {
      final controller = _TestPivController()
        ..polled = true
        ..functionSetVersion = FunctionSetVersion.v5
        ..extendedRetiredSlots = true
        ..slots[0x9C] = _slot(0x9C, AlgorithmType.mldsa65);
      Get.put<PivController>(controller);

      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      tester.widget<PivSlotListItem>(_slotItem('9C')).onTap();
      await tester.pumpAndSettle();

      expect(controller.detailsLoadCount, 1);
      expect(find.text('Self-sign'), findsOneWidget);
      expect(find.text('Generate CSR'), findsNothing);
      expect(find.text('Download Attestation'), findsOneWidget);
      await tester.ensureVisible(find.text('Generate Key'));
      await tester.tap(find.text('Generate Key'));
      await tester.pumpAndSettle();

      final algorithmDropdown = tester.widget<DropdownButton<AlgorithmType>>(
        find.byWidgetPredicate(
          (widget) => widget is DropdownButton<AlgorithmType>,
        ),
      );
      expect(algorithmDropdown.items!.map((item) => item.value), [
        AlgorithmType.mlkem768,
      ]);
    },
  );
}

Finder _inDialog(Finder finder) =>
    find.descendant(of: find.byType(Dialog), matching: finder);

Future<void> _tapDialog(WidgetTester tester, String label) async {
  final target = _inDialog(find.text(label));
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _openSigningDialog(
  WidgetTester tester,
  _TestPivController controller, {
  bool file = false,
}) async {
  controller
    ..polled = true
    ..slots[0x9C] = SlotInfo(
      0x9C,
      AlgorithmType.eccp256,
      PinPolicy.always,
      TouchPolicy.never,
      Origin.generated,
      const [1],
      false,
      0,
      0,
    );
  Get.put<PivController>(controller);
  await tester.pumpWidget(_app(theme: AppTheme.lightTheme));
  await tester.pumpAndSettle();
  tester.widget<PivSlotListItem>(_slotItem('9C')).onTap();
  await tester.pumpAndSettle();
  await _tapDialog(
    tester,
    file ? S.current.pivSignFile : S.current.pivSignMessage,
  );
}

Finder _inputField(String label) => find.ancestor(
  of: find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  ),
  matching: find.byType(TextFormField),
);

Finder _slotItem(String slotNumber) {
  return find.byWidgetPredicate(
    (widget) => widget is PivSlotListItem && widget.slotNumber == slotNumber,
  );
}

FilledButton _actionButton(WidgetTester tester, String label) {
  return tester.widget<FilledButton>(
    find.ancestor(of: find.text(label), matching: find.byType(FilledButton)),
  );
}

SlotInfo _slot(int number, AlgorithmType algorithm) => SlotInfo(
  number,
  algorithm,
  PinPolicy.once,
  TouchPolicy.never,
  Origin.generated,
  const [],
  false,
  0,
  0,
);

class _SignedMessageController extends _TestPivController {
  int signCount = 0;

  @override
  Future<PivSigningResult> signData(
    String slot,
    SlotInfo slotInfo,
    String pin,
    Uint8List data,
  ) async {
    signCount++;
    return PivSigned(
      Uint8List.fromList([
        for (var i = 0; i < 128; i++) ...[0, 1, 0xab, 0xff],
      ]),
    );
  }
}

class _PinFailureClient extends PivCardClient {
  int verifications = 0;

  @override
  Future<void> prepare() async {}

  @override
  Future<bool> verifyPin(String pin) async {
    verifications++;
    lastStatusWord = '63C2';
    return false;
  }
}

class _SigningFilePicker extends FilePickerPlatform {
  bool failRead = false;

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => [_SigningFile(failRead)];
}

final class _SigningFile extends PlatformFile {
  _SigningFile(this.failRead);
  final bool failRead;

  @override
  Uri get uri => Uri.parse('memory:example.txt');
  @override
  int lengthSync() => 3;
  @override
  Future<int> length() => xFile.length();
  @override
  Future<Uint8List> readAsBytes() async {
    if (failRead) throw StateError('File unavailable');
    return xFile.readAsBytes();
  }

  @override
  Stream<Uint8List> readAsByteStream() => xFile.openRead();
  @override
  String get name => 'example.txt';
  @override
  XFile get xFile => XFile.fromData(Uint8List.fromList([1, 2, 3]));
}

class _TestPivController extends PivController {
  _TestPivController({super.client});

  final pinRequests = <(bool, String, String)>[];

  @override
  Future<void> changePin(String oldPin, String newPin) async {
    pinRequests.add((false, oldPin, newPin));
  }

  @override
  Future<void> unblockPin(String puk, String newPin) async {
    pinRequests.add((true, puk, newPin));
  }

  @override
  Future<PivMacOsSetupPlan?> inspectMacOsSetup() async => null;

  bool interrupted = false;
  int checks = 0;
  int selfSignCalls = 0;
  @override
  Future<bool> reconcileSlot(PivSlotReview review) async {
    checks++;
    return review.slot == '9E';
  }

  @override
  PivPublicKey? publicKeyForSlot(SlotInfo slot) => slot.public.isEmpty
      ? super.publicKeyForSlot(slot)
      : PivPublicKey(
          algorithm: slot.algorithm,
          encodedSubjectPublicKeyInfo: Uint8List.fromList(slot.public),
        );
  int keyGenerations = 0;

  @override
  Future<bool> generateKey(
    String slot,
    AlgorithmType algorithm,
    PinPolicy pinPolicy,
    TouchPolicy touchPolicy,
    String pin,
    String managementKey,
    bool usePinOnly, {
    PivSlotReview? review,
  }) async {
    keyGenerations++;
    return true;
  }

  bool failRefresh = false;
  PivManagementKeyChangeResult keyChangeResult =
      PivManagementKeyChangeResult.success;
  int keyChanges = 0;
  bool pending = false;
  String replacement = '';
  List<String> continuationPins = [];
  @override
  bool get hasPendingManagementKeyChange => pending;
  @override
  bool get pendingManagementKeyRequiresPin => pending;
  @override
  String get pendingManagementKey => pending ? replacement : '';
  @override
  String get pendingPreviousManagementKey => pending ? '01' * 24 : '';
  @override
  PivManagementKeyChangeResult? get pendingManagementKeyResult =>
      pending ? keyChangeResult : null;
  @override
  Future<PivManagementKeyChangeResult> changeManagementKey(
    String currentKey,
    String newKey, {
    String pin = '',
    bool usePinOnly = false,
    bool storeOnDevice = false,
    TouchPolicy? touchPolicy,
  }) async {
    keyChanges++;
    pending = keyChangeResult != PivManagementKeyChangeResult.success;
    replacement = newKey;
    if (pending) polled = false;
    update();
    return keyChangeResult;
  }

  @override
  Future<PivManagementKeyChangeResult> continueManagementKeyChange(
    String pin,
  ) async {
    continuationPins.add(pin);
    pending = false;
    polled = true;
    update();
    return PivManagementKeyChangeResult.success;
  }

  List<Object>? disablePinOnlyArguments;

  @override
  Future<bool> disablePinOnlyMode(
    String pin,
    String currentManagementKey,
    String newManagementKey,
    bool usePinOnly,
  ) async {
    disablePinOnlyArguments = [
      pin,
      currentManagementKey,
      newManagementKey,
      usePinOnly,
    ];
    return true;
  }

  int refreshCount = 0;
  int detailsLoadCount = 0;

  Map<String, Object>? selfSignArguments;
  Uint8List? selfSignResult;

  @override
  Future<Uint8List?> generateSelfSignedCertificate(
    String slot,
    AlgorithmType algorithm,
    PinPolicy pinPolicy,
    TouchPolicy touchPolicy,
    String pin,
    String managementKey,
    Map<String, String> subject,
    List<String> subjectAlternativeNames,
    int validityDays,
    bool usePinOnly, {
    int keyUsage = 0,
    bool keyUsageCritical = true,
    List<String> extendedKeyUsage = const [],
    bool includeBasicConstraints = false,
    bool reuseExistingKey = false,
    PivSlotReview? review,
    PivMacOsSetupSlot? expectedState,
    String? expectedSerial,
  }) async {
    selfSignCalls++;
    if (interrupted) review!.stage = PivWriteStage.keyWrittenCertificatePending;
    selfSignArguments = {
      'slot': slot,
      'algorithm': algorithm,
      'pinPolicy': pinPolicy,
      'touchPolicy': touchPolicy,
      'subject': subject,
      'sans': subjectAlternativeNames,
      'validityDays': validityDays,
      'keyUsage': keyUsage,
      'keyUsageCritical': keyUsageCritical,
      'extendedKeyUsage': extendedKeyUsage,
      'includeBasicConstraints': includeBasicConstraints,
    };
    return selfSignResult;
  }

  @override
  void onReady() {}

  @override
  Future<void> doRefreshData() async {
    refreshCount++;
    if (failRefresh) throw StateError('readback interrupted');
  }

  @override
  Future<bool> loadSlotDetails(int slot) async {
    detailsLoadCount++;
    if (certificateSlots.contains(slot)) {
      certificateBytes.putIfAbsent(slot, () => Uint8List.fromList([1]));
    }
    return true;
  }

  // Widget tests run without the Rust bridge, so metadata parsing always
  // fails here; pretend a public key is available whenever a slot exists.
  @override
  Uint8List? publicKeyDerForSlot(int slot) {
    return super.publicKeyDerForSlot(slot) ??
        (slots[slot] != null ? Uint8List.fromList([1]) : null);
  }
}

Widget _app({ThemeData? theme}) {
  return GetMaterialApp(
    theme: theme,
    locale: const Locale('en'),
    localizationsDelegates: const [
      S.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: S.delegate.supportedLocales,
    home: const PivPage(),
  );
}

void _setFirmware(PivController controller, String version) {
  controller.firmwareVersion = FirmwareVersion.parse(version);
  controller.functionSetVersion = CanoKey.functionSetFromFirmwareVersion(
    version,
  );
  controller.algorithmExtensionConfig = version.startsWith('2.')
      ? PivAlgorithmExtensionConfig.legacyV2
      : PivAlgorithmExtensionConfig.defaults;
}
