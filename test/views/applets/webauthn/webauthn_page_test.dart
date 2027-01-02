import 'dart:typed_data';

import 'package:canokey_console/controller/applets/webauthn/webauthn_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/storage/local_storage.dart';
import 'package:canokey_console/helper/theme/app_theme.dart';
import 'package:canokey_console/models/webauthn.dart';
import 'package:canokey_console/views/applets/webauthn/dialogs/delete_dialog.dart';
import 'package:canokey_console/views/applets/webauthn/dialogs/view_user_id_dialog.dart';
import 'package:canokey_console/views/applets/webauthn/webauthn_page.dart';
import 'package:canokey_console/views/applets/webauthn/widgets/webauthn_credential_list.dart';
import 'package:canokey_console/views/applets/webauthn/widgets/webauthn_item_card.dart';
import 'package:canokey_console/views/layout/top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Controller extends WebAuthnController {
  int deletes = 0;
  @override
  void onReady() {}
  @override
  Future<void> delete(List<int> credentialId) async {
    deletes++;
  }
}

WebAuthnItem _item(int id, {bool long = false, String? algorithmLabel}) =>
    WebAuthnItem(
      rpId: long
          ? '${'long-subdomain-' * 8}.example.com'
          : 'site$id.example.com',
      userName: long ? 'long-account-name' * 8 : 'account$id',
      userDisplayName: long ? 'Long display name ' * 8 : 'Person $id',
      userId: [65, 66, id],
      credentialId: Uint8List.fromList([id]),
      algorithmLabel: algorithmLabel,
    );

void main() {
  setUp(() async {
    Get.testMode = true;
    SharedPreferences.setMockInitialValues({});
    await LocalStorage.init();
  });
  tearDown(Get.reset);

  testWidgets('same-site credentials stay distinct in wide and stacked rows', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = _Controller();
    final items = List.generate(7, _item);
    items[1].rpId = items[0].rpId;
    for (final width in [368.0, 720.0, 1200.0, 1700.0]) {
      tester.view.physicalSize = Size(width, 1800);
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: SingleChildScrollView(
              child: WebAuthnCredentialList(
                items: items,
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final cards = find.byType(WebAuthnItemCard);
      final first = tester.getRect(cards.first);
      expect(first.width, width);
      expect(
        tester.getTopLeft(cards.at(1)).dy,
        greaterThanOrEqualTo(first.bottom),
      );
      expect(find.text('site0.example.com'), findsNWidgets(2));
      expect(
        tester.widget(cards.first).key,
        isNot(tester.widget(cards.at(1)).key),
      );
      final site = tester.getRect(find.text('site0.example.com').first);
      final user = tester.getRect(find.text('Person 0'));
      if (width < 720) {
        expect(user.top, greaterThanOrEqualTo(site.bottom));
      } else {
        expect(user.left, greaterThan(site.right));
        final menu = find.descendant(
          of: cards.first,
          matching: find.byType(IconButton),
        );
        expect(
          tester.getCenter(menu).dx,
          closeTo(
            tester
                .getCenter(
                  find.descendant(
                    of: cards.at(1),
                    matching: find.byType(IconButton),
                  ),
                )
                .dx,
            1,
          ),
        );
      }
      expect(find.text('ES256'), findsNothing);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: WebAuthnCredentialList(
            items: [items.first],
            controller: controller,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(WebAuthnItemCard)).width, 1700);
  });

  testWidgets(
    'long card content fits narrow screens and large text in both themes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 1000);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final dark in [false, true]) {
        await tester.pumpWidget(
          _app(
            Scaffold(
              body: SingleChildScrollView(
                child: WebAuthnCredentialList(
                  items: [_item(1, long: true)],
                  controller: _Controller(),
                ),
              ),
            ),
            dark: dark,
            scale: 2,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find
              .byTooltip(
                MaterialLocalizations.of(
                  tester.element(find.byType(WebAuthnItemCard)),
                ).moreButtonTooltip,
              )
              .hitTestable(),
          findsOneWidget,
        );
      }
    },
  );

  testWidgets('menu opens user ID and requires confirmation before deletion', (
    tester,
  ) async {
    final controller = _Controller();
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: WebAuthnCredentialList(
            items: [_item(1, algorithmLabel: 'ML-DSA-44')],
            controller: controller,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ML-DSA-44'), findsOneWidget);
    await tester.tap(
      find.byTooltip(
        MaterialLocalizations.of(tester.element(find.byType(WebAuthnItemCard)))
            .moreButtonTooltip,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.current.viewUserId));
    await tester.pumpAndSettle();
    expect(find.byType(WebAuthnViewUserIdDialog), findsOneWidget);
    Get.back();
    await tester.pumpAndSettle();
    await tester.tap(
      find.byTooltip(
        MaterialLocalizations.of(tester.element(find.byType(WebAuthnItemCard)))
            .moreButtonTooltip,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.current.delete));
    await tester.pumpAndSettle();
    expect(find.byType(WebAuthnDeleteDialog), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(WebAuthnDeleteDialog),
        matching: find.text('site1.example.com'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(WebAuthnDeleteDialog),
        matching: find.text('account1'),
      ),
      findsOneWidget,
    );
    expect(controller.deletes, 0);
    await tester.tap(find.text(S.current.cancel));
    await tester.pumpAndSettle();
    expect(controller.deletes, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'disabled WebAuthn removes credentials and search instead of reporting an empty list',
    (tester) async {
      final controller = _Controller()..polled = true;
      Get.put<WebAuthnController>(controller);
      await tester.pumpWidget(
        _app(const WebAuthnPage(), route: '/applets/webauthn'),
      );
      await tester.pumpAndSettle();
      expect(find.text(S.current.noCredential), findsOneWidget);
      controller.webAuthnItems.add(_item(1));
      controller.disabledMessage = 'WebAuthn unavailable';
      controller.update();
      await tester.pumpAndSettle();
      expect(find.text('WebAuthn unavailable'), findsOneWidget);
      expect(find.text(S.current.noCredential), findsNothing);
      expect(find.byType(WebAuthnItemCard), findsNothing);
      expect(find.byType(TextFormField), findsNothing);
    },
  );

  testWidgets('page searches usernames and retains header for empty results', (
    tester,
  ) async {
    final controller = _Controller()
      ..polled = true
      ..webAuthnItems.addAll([_item(1), _item(2)]);
    Get.put<WebAuthnController>(controller);
    await tester.pumpWidget(
      _app(const WebAuthnPage(), route: '/applets/webauthn'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(WebAuthnItemCard), findsNWidgets(2));
    await tester.enterText(find.byType(TextFormField), 'ACCOUNT2');
    await tester.pumpAndSettle();
    expect(find.byType(WebAuthnItemCard), findsOneWidget);
    expect(find.text('Person 2'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'no-match');
    await tester.pumpAndSettle();
    expect(find.text(S.current.noMatchingCredential), findsOneWidget);
    expect(find.byType(TextFormField).hitTestable(), findsOneWidget);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(TopBar), matching: find.text('WebAuthn')),
      findsOneWidget,
    );
    expect(find.text(S.current.noMatchingCredential), findsOneWidget);
    await tester.tap(find.text(S.current.clearSearch));
    await tester.pumpAndSettle();
    expect(find.byType(WebAuthnItemCard), findsNWidgets(2));
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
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
