import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:canokey_console/helper/utils/admin_card.dart';
import 'package:get/get.dart';
import 'package:canokey_console/src/rust/api/protocol.dart'
    show CardMedium, DeviceFeatures;

class AppletSwitchStatus {
  final DeviceFeatures? device;
  final CardMedium? medium;
  final FirmwareVersion firmwareVersion;
  final FunctionSetVersion functionSetVersion;
  final Set<Func> functionSet;
  final bool featureSwitchesSupported;
  final bool passEnabled;
  final bool openPgpUsbEnabled;
  final bool openPgpNfcEnabled;
  final bool pivUsbEnabled;
  final bool pivNfcEnabled;
  final bool webAuthnEnabled;

  const AppletSwitchStatus({
    this.device,
    this.medium,
    required this.firmwareVersion,
    required this.functionSetVersion,
    required this.functionSet,
    required this.featureSwitchesSupported,
    required this.passEnabled,
    required this.openPgpUsbEnabled,
    required this.openPgpNfcEnabled,
    required this.pivUsbEnabled,
    required this.pivNfcEnabled,
    required this.webAuthnEnabled,
  });

  factory AppletSwitchStatus.fromConfig({
    required FirmwareVersion firmwareVersion,
    required FunctionSetVersion functionSetVersion,
    required List<int> config,
    DeviceFeatures? device,
    CardMedium? medium,
  }) {
    final supported =
        functionSetVersion == FunctionSetVersion.v5 &&
        config.length >= 6 &&
        device?.featureMask != 0;
    // Some firmware sets all flags, including routes absent on the board.
    final flags = supported ? config[5] & (device?.featureMask ?? 0x3f) : 0;
    bool enabled(Func feature) =>
        !supported || flags & CanoKey.featureBits[feature]! != 0;
    return AppletSwitchStatus(
      device: device,
      medium: medium,
      firmwareVersion: firmwareVersion,
      functionSetVersion: functionSetVersion,
      functionSet: CanoKey.supportedFunctions(functionSetVersion, device),
      featureSwitchesSupported: supported,
      passEnabled: enabled(Func.passSwitch),
      openPgpUsbEnabled: enabled(Func.openPgpCcIdSwitch),
      openPgpNfcEnabled: enabled(Func.openPgpNfcSwitch),
      pivUsbEnabled: enabled(Func.pivCcIdSwitch),
      pivNfcEnabled: enabled(Func.pivNfcSwitch),
      webAuthnEnabled: enabled(Func.webAuthnSwitch),
    );
  }

  bool get _usesNfc =>
      medium == null ? SmartCard.usesNfc : medium == CardMedium.nfc;

  bool get openPgpEnabled => _usesNfc ? openPgpNfcEnabled : openPgpUsbEnabled;

  bool get pivEnabled => _usesNfc ? pivNfcEnabled : pivUsbEnabled;
}

class AppletSwitches {
  static Future<AppletSwitchStatus> readStatus({
    AdminCardClient? client,
  }) async {
    final card = client ?? AdminCardClient();
    await card.prepare();
    final firmware = await card.readFirmwareVersion();
    final functionSetVersion = CanoKey.functionSetFromFirmwareVersion(firmware);
    final config = functionSetVersion == FunctionSetVersion.v5
        ? await card.readConfig()
        : const <int>[];
    return AppletSwitchStatus.fromConfig(
      firmwareVersion: FirmwareVersion.parse(firmware),
      functionSetVersion: functionSetVersion,
      config: config,
      device: card.lease.features,
      medium: card.lease.medium,
    );
  }

  static String disabledMessage(String appletName) {
    return S.of(Get.context!).appletDisabled(appletName);
  }
}
