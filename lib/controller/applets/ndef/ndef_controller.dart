import 'package:canokey_console/controller/base/admin.dart';
import 'package:canokey_console/controller/base/polling_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/admin_theme.dart';
import 'package:canokey_console/helper/utils/admin_card.dart';
import 'package:canokey_console/helper/utils/applet_switches.dart';
import 'package:canokey_console/helper/utils/logging.dart';
import 'package:canokey_console/helper/utils/ndef_card.dart';
import 'package:canokey_console/helper/utils/prompts.dart';
import 'package:canokey_console/helper/utils/screenshot_mode.dart';
import 'package:canokey_console/helper/utils/smartcard.dart';
import 'package:canokey_console/models/ndef.dart';
import 'package:canokey_console/models/canokey.dart';
import 'package:logger/logger.dart';
import 'package:ndef/ndef.dart';

class NdefController extends PollingController with AdminApplet {
  NdefController({NdefCardClient? client, AdminCardClient? adminClient})
    : _client = client ?? NdefCardClient(),
      _adminClient = adminClient;

  static const int defaultMaxMessageLength = 1022;
  final NdefCardClient _client;
  final AdminCardClient? _adminClient;

  @override
  AdminCardClient get adminCardClient => _adminClient ?? super.adminCardClient;

  String? _cardSerial;
  String? get cardSerial => _cardSerial;

  List<NDEFRecord> records = [];
  int maxMessageLength = defaultMaxMessageLength;
  bool readOnly = false;
  bool dirty = false;
  bool writing = false;
  String? disabledMessage;
  String? decodeError;

  @override
  Logger get log => Logging.logger('NDEF:Controller');

  int get messageLength {
    try {
      return NdefDocument(records).encodedLength;
    } catch (_) {
      return maxMessageLength + 1;
    }
  }

  bool get exceedsCapacity => messageLength > maxMessageLength;

  bool get canEdit => polled && !readOnly && decodeError == null && !writing;

  bool get canSave => canEdit && dirty && !exceedsCapacity;

  @override
  void onClose() {
    _client.cancelPendingOperations();
    super.onClose();
  }

  @override
  Future<void> doRefreshData() => _readData();

  Future<void> discardDraftAndRefresh() async {
    if (writing) return;
    writing = true;
    update();
    try {
      await _readData(discardDraft: true);
    } finally {
      writing = false;
      update();
    }
  }

  Future<bool> _supportsNdef() async {
    await adminCardClient.prepareIfStale();
    if (adminCardClient.lease.features?.ndef != false) return true;
    disabledMessage = S.current.notSupported;
    polled = false;
    update();
    return false;
  }

  Future<void> _readData({bool discardDraft = false}) async {
    log.t('Call NdefController.doRefreshData');
    if (ScreenshotMode.enabled) {
      records = ScreenshotMode.ndefRecords();
      maxMessageLength = defaultMaxMessageLength;
      readOnly = false;
      dirty = false;
      writing = false;
      disabledMessage = null;
      decodeError = null;
      polled = true;
      update();
      return;
    }

    await SmartCard.process((String sn) async {
      if (dirty && !discardDraft && !_matchesCard(sn, _cardSerial)) return;

      if (!await _supportsNdef()) return;
      final cardData = await _client.read();
      if (cardData == null) {
        disabledMessage = AppletSwitches.disabledMessage('NFC Tag');
        polled = false;
        update();
        return;
      }
      _cardSerial = sn.isEmpty ? null : sn;
      maxMessageLength = cardData.maxMessageLength;
      readOnly = cardData.readOnly;
      if (!dirty || discardDraft) {
        try {
          records = NdefDocument.decode(cardData.message).records;
          decodeError = null;
        } catch (error, stackTrace) {
          records = [];
          decodeError = S.current.ndefInvalidMessage;
          log.w(
            'Failed to decode NDEF message',
            error: error,
            stackTrace: stackTrace,
          );
        }
        dirty = false;
      }

      disabledMessage = null;
      polled = true;
      update();
    });
  }

  bool _matchesCard(String serial, String? expectedSerial) {
    if (serial.isNotEmpty && serial == expectedSerial) return true;
    Prompts.showPrompt(
      S.current.ndefUseOriginalCard,
      ContentThemeColor.warning,
    );
    return false;
  }

  Future<bool> changeReadOnly(
    bool value, {
    required String expectedSerial,
  }) async {
    if (writing || !polled || !_matchesCard(expectedSerial, _cardSerial)) {
      return false;
    }
    if (value == readOnly) return true;

    writing = true;
    update();
    try {
      var saved = false;
      await SmartCard.process((String sn) async {
        if (!_matchesCard(sn, expectedSerial) ||
            !_matchesCard(sn, _cardSerial) ||
            !await authenticateFor(sn, [Func.ndefReadonly])) {
          return;
        }

        await adminCardClient.setNdefReadOnly(
          value,
          pin: adminPinForCurrentLease,
        );
        saved = true;
        readOnly = value;
        Prompts.showPrompt(
          S.current.successfullyChanged,
          ContentThemeColor.success,
        );
        await refreshAfterWrite(() async {
          final cardData = await _client.read();
          if (cardData == null) throw StateError('NDEF applet unavailable');
          readOnly = cardData.readOnly;
          maxMessageLength = cardData.maxMessageLength;
        });
      });
      return saved;
    } finally {
      writing = false;
      update();
    }
  }

  void addRecord(NDEFRecord record) {
    log.t('Call NdefController.addRecord');
    records.add(record);
    _markDirty();
  }

  void updateRecord(int index, NDEFRecord record) {
    log.t('Call NdefController.updateRecord');
    records[index] = record;
    _markDirty();
  }

  void removeRecord(int index) {
    log.t('Call NdefController.removeRecord');
    records.removeAt(index);
    _markDirty();
  }

  void moveRecord(int from, int to) {
    log.t('Call NdefController.moveRecord');
    if (from == to || from < 0 || from >= records.length) return;
    if (to < 0 || to >= records.length) return;
    final record = records.removeAt(from);
    records.insert(to, record);
    _markDirty();
  }

  Future<void> save() async {
    log.t('Call NdefController.save');
    if (!canSave) return;

    final expectedSerial = _cardSerial;
    final message = NdefDocument(records).encode();
    if (message.length > maxMessageLength) {
      Prompts.showPrompt(
        S.current.ndefCapacityExceeded,
        ContentThemeColor.danger,
      );
      return;
    }

    writing = true;
    update();
    try {
      await SmartCard.process((String sn) async {
        if (!_matchesCard(sn, expectedSerial) || !await _supportsNdef()) return;
        if (!await _client.write(message)) {
          disabledMessage = AppletSwitches.disabledMessage('NFC Tag');
          polled = false;
          update();
          return;
        }

        dirty = false;
        Prompts.showPrompt(
          S.current.ndefSaved,
          ContentThemeColor.success,
          forceSnackBar: true,
        );
        log.i('Successfully wrote ${message.length} bytes of NDEF data');
      });
    } on NdefReadOnlyException {
      readOnly = true;
      Prompts.showPrompt(S.current.ndefReadOnly, ContentThemeColor.danger);
    } finally {
      writing = false;
      update();
    }
  }

  void _markDirty() {
    dirty = true;
    update();
  }
}
