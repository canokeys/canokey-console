import 'package:canokey_console/helper/utils/logging.dart';
import 'package:canokey_console/src/rust/api/protocol.dart' show DeviceFeatures;
import 'package:canokey_console/models/keyboard_keymap.dart';

final log = Logging.logger('CanoKey:Model');

enum Applet {
  openpgp(name: 'OpenPGP'),
  piv(name: 'PIV'),
  webauthn(name: 'WebAuthn'),
  oath(name: 'OTP'),
  ndef(name: 'NFC Tag'),
  pass(name: 'Pass');

  const Applet({required this.name});
  final String name;
}

enum Func {
  changeAdminPin,
  led,
  hotp,
  ndefEnabled,
  ndefReadonly,
  webusbLandingPage,
  keyboardWithReturn,
  sigTouch,
  decTouch,
  autTouch,
  touchCacheTime,
  nfcSwitch,
  resetOpenPgp,
  resetPiv,
  resetOath,
  resetNdef,
  resetWebAuthn,
  resetPass,
  factoryReset,
  webAuthnSm2Support,
  webAuthnAuthenticatorConfig,
  pass,
  passHmacSha1,
  keyboardKeymap,
  dynamicOathCapacity,
  dynamicWebAuthnCapacity,
  pinRetryConfig,
  passSwitch,
  openPgpCcIdSwitch,
  openPgpNfcSwitch,
  pivCcIdSwitch,
  pivNfcSwitch,
  webAuthnSwitch,
}

enum FunctionSetVersion {
  v1, // led, hotp, ndef readonly, sig/dec/aut touch, touch cache time
  v2, // led, hotp, ndef enabled/readonly, webusb landing page
  v3, // led, hotp, ndef enabled/readonly, webusb landing page, hotp return switch
  v4, // led, ndef enabled/readonly, webusb landing page, nfc switch
  v5, // CanoKey Core 3.1.0 capabilities
}

class FirmwareVersion implements Comparable<FirmwareVersion> {
  final int major;
  final int minor;
  final int patch;

  const FirmwareVersion(this.major, this.minor, this.patch);

  factory FirmwareVersion.parse(String value) {
    final match =
        RegExp(r'^(\d+)(?:\.(\d+))?(?:\.(\d+))?').firstMatch(value.trim());
    if (match == null) {
      log.w('Failed to parse firmware version: $value');
      return const FirmwareVersion(0, 0, 0);
    }
    return FirmwareVersion(
      int.parse(match.group(1)!),
      int.parse(match.group(2) ?? '0'),
      int.parse(match.group(3) ?? '0'),
    );
  }

  @override
  int compareTo(FirmwareVersion other) {
    final majorCompare = major.compareTo(other.major);
    if (majorCompare != 0) {
      return majorCompare;
    }
    final minorCompare = minor.compareTo(other.minor);
    if (minorCompare != 0) {
      return minorCompare;
    }
    return patch.compareTo(other.patch);
  }

  bool operator <(FirmwareVersion other) => compareTo(other) < 0;
}

class StorageUsage {
  final int usedKiB;
  final int totalKiB;
  final List<AppletStorageUsage> applets;

  StorageUsage({
    required this.usedKiB,
    required this.totalKiB,
    this.applets = const [],
  });
}

class AppletStorageUsage {
  final int id;
  final String name;
  final int logicalBytes;
  final bool hasMissingSources;

  AppletStorageUsage({
    required this.id,
    required this.name,
    required this.logicalBytes,
    required this.hasMissingSources,
  });
}

class CanoKey {
  final DeviceFeatures? features;
  final String model;
  final String sn;
  final String chipId;
  final String firmwareVersion;
  final String? coreCommit;
  final FunctionSetVersion functionSetVersion;
  final bool ledOn;
  final bool hotpOn;
  final bool ndefReadonly;
  final bool ndefEnabled;
  final bool webusbLandingEnabled;
  final bool keyboardWithReturn;
  final bool sigTouch;
  final bool decTouch;
  final bool autTouch;
  final int touchCacheTime;
  final bool nfcEnabled;
  final bool passEnabled;
  final bool openPgpCcIdEnabled;
  final bool openPgpNfcEnabled;
  final bool pivCcIdEnabled;
  final bool pivNfcEnabled;
  final bool webAuthnEnabled;
  final bool featureSwitchesSupported;
  final StorageUsage? storageUsage;
  final KeyboardKeymapState? keyboardKeymap;

  CanoKey(
      {this.features,
      required this.model,
      required this.sn,
      required this.chipId,
      required this.firmwareVersion,
      this.coreCommit,
      required this.functionSetVersion,
      required this.ledOn,
      required this.hotpOn,
      required this.ndefReadonly,
      required this.ndefEnabled,
      required this.webusbLandingEnabled,
      required this.keyboardWithReturn,
      required this.sigTouch,
      required this.decTouch,
      required this.autTouch,
      required this.touchCacheTime,
      required this.nfcEnabled,
      this.passEnabled = true,
      this.openPgpCcIdEnabled = true,
      this.openPgpNfcEnabled = true,
      this.pivCcIdEnabled = true,
      this.pivNfcEnabled = true,
      this.webAuthnEnabled = true,
      this.featureSwitchesSupported = false,
      this.storageUsage,
      this.keyboardKeymap});

  Set<Func> getFunctionSet() {
    final functions = supportedFunctions(functionSetVersion, features);
    if (!featureSwitchesSupported) functions.removeAll(featureBits.keys);
    return functions;
  }

  static const featureBits = <Func, int>{
    Func.passSwitch: 1 << 0,
    Func.openPgpCcIdSwitch: 1 << 1,
    Func.openPgpNfcSwitch: 1 << 2,
    Func.pivCcIdSwitch: 1 << 3,
    Func.pivNfcSwitch: 1 << 4,
    Func.webAuthnSwitch: 1 << 5,
  };

  static Set<Func> supportedFunctions(FunctionSetVersion version, DeviceFeatures? device) {
    final functions = functionSet(version);
    if (device == null) return functions;
    functions.removeWhere((feature) {
      final bit = featureBits[feature];
      if (bit != null) return (device.featureMask & bit) == 0;
      return switch (feature) {
        Func.led => !device.led,
        Func.ndefEnabled || Func.ndefReadonly || Func.resetNdef => !device.ndef,
        Func.nfcSwitch => !device.nfcSwitch,
        Func.webusbLandingPage => !device.webusb,
        Func.pass || Func.passHmacSha1 || Func.resetPass => !device.pass,
        Func.hotp || Func.keyboardWithReturn || Func.keyboardKeymap => !device.keyboard,
        Func.sigTouch || Func.decTouch || Func.autTouch || Func.touchCacheTime => !device.touch,
        Func.factoryReset => !device.factoryReset,
        _ => false,
      };
    });
    return functions;
  }

  static Set<Func> functionSet(FunctionSetVersion functionSetVersion) {
    switch (functionSetVersion) {
      case FunctionSetVersion.v1:
        return {
          ..._baseAdminFunctions,
          Func.led,
          Func.hotp,
          Func.ndefReadonly,
          Func.resetNdef,
          Func.sigTouch,
          Func.decTouch,
          Func.autTouch,
          Func.touchCacheTime
        };
      case FunctionSetVersion.v2:
        return {
          ..._baseAdminFunctions,
          Func.led,
          Func.hotp,
          Func.webusbLandingPage,
          Func.ndefEnabled,
          Func.ndefReadonly,
          Func.resetNdef,
        };
      case FunctionSetVersion.v3:
        return {
          ..._baseAdminFunctions,
          Func.led,
          Func.hotp,
          Func.webusbLandingPage,
          Func.ndefEnabled,
          Func.ndefReadonly,
          Func.keyboardWithReturn,
          Func.resetNdef,
        };
      case FunctionSetVersion.v4:
        return {
          ..._baseAdminFunctions,
          Func.led,
          Func.webusbLandingPage,
          Func.ndefEnabled,
          Func.ndefReadonly,
          Func.resetNdef,
          Func.nfcSwitch,
          Func.resetWebAuthn,
          Func.resetPass,
          Func.webAuthnSm2Support,
          Func.webAuthnAuthenticatorConfig,
          Func.pass,
        };
      case FunctionSetVersion.v5:
        return {
          ..._baseAdminFunctions,
          Func.led,
          Func.webusbLandingPage,
          Func.ndefEnabled,
          Func.ndefReadonly,
          Func.resetNdef,
          Func.nfcSwitch,
          Func.resetWebAuthn,
          Func.resetPass,
          Func.webAuthnSm2Support,
          Func.webAuthnAuthenticatorConfig,
          Func.pass,
          Func.passHmacSha1,
          Func.keyboardKeymap,
          Func.dynamicOathCapacity,
          Func.dynamicWebAuthnCapacity,
          Func.pinRetryConfig,
          ...featureBits.keys,
        };
    }
  }

  static const Set<Func> _baseAdminFunctions = {
    Func.changeAdminPin,
    Func.resetOpenPgp,
    Func.resetPiv,
    Func.resetOath,
    Func.factoryReset,
  };

  static FunctionSetVersion functionSetFromFirmwareVersion(
      String firmwareVersion) {
    final version = FirmwareVersion.parse(firmwareVersion);
    if (version < const FirmwareVersion(1, 5, 0)) {
      log.i("Function Set: V1");
      return FunctionSetVersion.v1;
    } else if (version < const FirmwareVersion(1, 6, 2)) {
      log.i("Function Set: V2");
      return FunctionSetVersion.v2;
    } else if (version < const FirmwareVersion(3, 0, 0)) {
      log.i("Function Set: V3");
      return FunctionSetVersion.v3;
    } else if (version < const FirmwareVersion(3, 1, 0)) {
      log.i("Function Set: V4");
      return FunctionSetVersion.v4;
    }
    log.i("Function Set: V5");
    return FunctionSetVersion.v5;
  }
}
