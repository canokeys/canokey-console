import 'dart:typed_data';

import 'package:canokey_console/controller/applets/oath/oath_controller.dart';
import 'package:canokey_console/controller/applets/oath/qr_scan_result.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/storage/local_storage.dart';
import 'package:canokey_console/helper/utils/logging.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/widgets/poll_canokey_screen.dart';
import 'package:canokey_console/src/rust/api/decode.dart';
import 'package:canokey_console/views/applets/oath/dialogs/add_account_dialog.dart';
import 'package:canokey_console/views/applets/oath/dialogs/qr_scanner_dialog.dart';
import 'package:canokey_console/views/applets/oath/widgets/oath_account_list.dart';
import 'package:canokey_console/views/applets/oath/widgets/top_actions.dart';
import 'package:canokey_console/views/layout/layout.dart';
import 'package:canokey_console/views/layout/list_tools.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as webrtc;
import 'package:get/get.dart';

final log = Logging.logger('OATH:View');

class OathPage extends StatefulWidget {
  const OathPage({super.key});

  @override
  State<OathPage> createState() => _OathPageState();
}

class _OathPageState extends State<OathPage> {
  final OathController controller = Get.put(OathController());
  final RxString searchText = ''.obs;
  final RxBool sortAlphabetically = false.obs;

  late final Worker _qrScanWorker;
  late final Worker _sortWorker;

  @override
  void initState() {
    super.initState();
    Get.put(searchText, tag: 'oath_search');
    Get.put(sortAlphabetically, tag: 'oath_sort');

    // Load saved preference
    sortAlphabetically.value = LocalStorage.getOathSortAlphabetically();

    // Save preference when it changes
    _sortWorker = ever(sortAlphabetically, (bool value) {
      LocalStorage.setOathSortAlphabetically(value);
    });

    _qrScanWorker = ever(controller.qrScanResult, (QrScanResult? result) {
      if (result != null) {
        AddAccountDialog.show(
          controller.addAccount,
          initialIssuer: result.issuer,
          initialAccount: result.account,
          initialSecret: result.secret,
          initialCounter: result.initValue,
          initialType: result.type,
          initialAlgorithm: result.algo,
          initialDigits: result.digits,
        );
      }
    });
  }

  @override
  void dispose() {
    _qrScanWorker.dispose();
    _sortWorker.dispose();
    Get.delete<RxString>(tag: 'oath_search');
    Get.delete<RxBool>(tag: 'oath_sort');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      GetBuilder(init: controller, builder: (_) => _buildLayout(context));

  Widget _buildLayout(BuildContext context) {
    return Layout(
      pageWidth: controller.polled ? PageWidth.credentials : PageWidth.status,
      title:
          MediaQuery.sizeOf(context).width < 480 &&
              MediaQuery.textScalerOf(context).scale(20) > 26
          ? "OTP"
          : S.of(context).otpTitle,
      onRefresh: controller.refreshData,
      topActions: TopActions(
        controller: controller,
        onQrScan: () => QrScannerDialog.show(
          onQrCodeScanned: (value) => controller.parseUri(value),
        ),
        onScreenCapture: _showScreenCapture,
        onManualAdd: () => AddAccountDialog.show(controller.addAccount),
      ),
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (!controller.polled) {
      return PollCanoKeyScreen(
        previouslyRead: controller.sourceSerial != null,
        onRead: controller.refreshData,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTools(
          query: searchText,
          alphabetical: sortAlphabetically,
          hint: S.of(context).oathSearch,
          refresh: controller.refreshData,
        ),
        Obx(() {
          final filteredMap = searchText.value.isEmpty
              ? controller.oathMap
              : Map.fromEntries(
                  controller.oathMap.entries.where(
                    (entry) => entry.key.toLowerCase().contains(
                      searchText.value.toLowerCase(),
                    ),
                  ),
                );
          if (filteredMap.isEmpty) {
            return ListMessage(
              message: controller.oathMap.isEmpty
                  ? S.of(context).otpEmpty
                  : S.of(context).otpNoResults,
              query: searchText,
            );
          }
          final names = filteredMap.keys.toList();
          if (sortAlphabetically.value) {
            names.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
          }
          return OathAccountList(
            accounts: {for (final name in names) name: filteredMap[name]!},
            controller: controller,
          );
        }),
      ],
    );
  }

  void _showScreenCapture() async {
    log.t('Call _OathPageState._showScreenCapture');
    var sources = <webrtc.DesktopCapturerSource?>[null];
    if (webrtc.WebRTC.platformIsDesktop) {
      try {
        final desktopSources = await webrtc.desktopCapturer.getSources(
          types: [webrtc.SourceType.Screen],
        );
        if (desktopSources.isNotEmpty) {
          sources = desktopSources;
        }
      } catch (e) {
        log.w('Cannot enumerate screens, using the default screen', error: e);
      }
    }

    for (final source in sources) {
      try {
        log.i('Capturing screen for QR scanning');
        final buffer = await _captureScreen(source);
        final start = DateTime.now();
        final result = decodePngQrcode(pngFile: buffer.asUint8List());
        log.d('Decoded QR code: $result');
        log.i(
          'Rust decodePngQrcode took: ${DateTime.now().difference(start).inMilliseconds}ms',
        );
        controller.parseUri(result);
        return;
      } catch (e) {
        log.w(
          'Cannot decode QR code from ${source?.name ?? 'default'}',
          error: e,
        );
      }
    }

    if (mounted) {
      Prompts.showPrompt(S.of(context).oathNoQr, PromptType.danger);
    }
  }

  Future<ByteBuffer> _captureScreen(
    webrtc.DesktopCapturerSource? source,
  ) async {
    final stream = await webrtc.navigator.mediaDevices.getDisplayMedia({
      'audio': false,
      'video': source == null
          ? true
          : {
              'deviceId': {'exact': source.id},
            },
    });
    try {
      final tracks = stream.getVideoTracks();
      if (tracks.isEmpty) {
        throw StateError('Screen capture returned no video track');
      }
      return await tracks.first.captureFrame();
    } finally {
      for (final track in stream.getTracks()) {
        track.stop();
      }
    }
  }
}
