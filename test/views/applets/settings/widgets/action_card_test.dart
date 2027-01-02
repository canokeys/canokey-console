import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/src/rust/api/protocol.dart' show CardMedium;
import 'package:canokey_console/views/applets/settings/widgets/action_card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the reset prompt follows the intended physical connection', () {
    for (final (mobile, external, connection, expected) in [
      (true, false, ConnectionType.none, CardMedium.nfc),
      (true, false, ConnectionType.nfc, CardMedium.nfc),
      (true, false, ConnectionType.ccid, CardMedium.usb),
      (false, true, ConnectionType.ccid, CardMedium.nfc),
      (false, false, ConnectionType.ccid, CardMedium.usb),
      (false, false, ConnectionType.webusb, CardMedium.usb),
    ]) {
      expect(
        factoryResetMedium(
          mobile: mobile,
          externalReader: external,
          connectionType: connection,
        ),
        expected,
      );
    }
  });
}
