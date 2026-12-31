import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/helper/utils/apple_device.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:get/get.dart';

class Hints {
  static String readerStatus(S s) => switch (SmartCard.readers.state) {
    ReaderState.automatic => s.readerAutomatic,
    ReaderState.unavailable => s.readerMissing,
    ReaderState.waiting => s.readerWaiting,
    ReaderState.reading => s.readerReading,
    ReaderState.connected => s.readerReady,
    ReaderState.unsupported => s.readerUnsupported,
    ReaderState.denied => s.readerDenied,
    ReaderState.failed => s.readerFailed,
  };

  static bool get canRead => isWeb() || isIOSApp();

  static String get pollCanoKeyPrompt {
    if (SmartCard.readers.external) return readerStatus(S.of(Get.context!));
    if (isAndroidApp()) {
      return S.of(Get.context!).androidPollCanoKeyPrompt;
    }
    if (isIOSApp()) {
      if (AppleDevice.isIPad) {
        return S.of(Get.context!).desktopPollCanoKeyPrompt;
      }
      return S.of(Get.context!).iosPollCanoKeyPrompt;
    }
    if (isWeb()) {
      return S.of(Get.context!).webPollCanoKeyPrompt;
    }
    if (isDesktop()) {
      if (SmartCard.connectionError != null) {
        return '${S.of(Get.context!).desktopPollError}\n\n${SmartCard.connectionError!}';
      }
      return S.of(Get.context!).desktopPollCanoKeyPrompt;
    }
    return "";
  }
}
