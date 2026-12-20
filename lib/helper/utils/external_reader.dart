part of 'smartcard.dart';

enum ReaderState {
  automatic,
  unavailable,
  waiting,
  reading,
  connected,
  unsupported,
  denied,
  failed,
}

/// Only the selected slot may publish a card. Reader events invalidate the
/// lease immediately, while teardown and APDUs wait for the use-case queue.
class ReaderSelection extends ChangeNotifier {
  String? _selected;
  String? get selected => _selected;
  bool get external => _selected != null;
  List<String> _names = const [];
  List<String> get names => _names;
  ReaderState _state = ReaderState.automatic;
  ReaderState get state => _state;

  CcidReader? _reader;
  StreamSubscription<CcidSlotStatus>? _events;
  Timer? _settle;
  int? _slotGeneration;
  int get _epoch => changes.value;
  bool _paused = false;
  bool _opening = false;
  bool _switching = false;
  Completer<void>? _builtInGate;
  final changes = ValueNotifier<int>(0);

  void _setState(ReaderState value) {
    if (value == _state) return;
    _state = value;
    notifyListeners();
  }

  void _invalidate() {
    _settle?.cancel();
    _settle = null;
    SmartCard._sessions.invalidate();
    SmartCard.connectionType = ConnectionType.none;
    SmartCard._currentSN = '';
    SmartCard._ccidBootstrapSerial = null;
    changes.value++;
  }

  Future<void> select(String? name) async {
    if (isWeb()) return;
    if (_switching) return;
    _switching = true;
    try {
      await _switchTo(name);
    } finally {
      _switching = false;
    }
    await SmartCard._pollCcidOnce();
  }

  Future<void> _switchTo(String? name) async {
    _selected = name;
    _invalidate();
    _state = external ? ReaderState.unavailable : ReaderState.automatic;
    notifyListeners();
    if (isAndroidApp() && external) {
      _builtInGate ??= Completer<void>();
      SmartCard._beginAndroidNfcOperation();
      SmartCard.nfcState = NfcState.mute;
      final reset = SmartCard._androidNfcPollReset;
      if (reset != null && !reset.isCompleted) {
        reset.complete();
        try {
          await FlutterNfcKit.finish();
        } catch (error) {
          log.w('Failed to stop built-in NFC', error: error);
        }
      }
    }
    await SmartCard._sessions.run((_) => _close());
    if (!external && isAndroidApp()) {
      SmartCard.nfcState = NfcState.idle;
      _builtInGate?.complete();
      _builtInGate = null;
    }
    if (LocalStorage.externalReader != name) {
      await LocalStorage.setExternalReader(name);
    }
  }

  void _lifecycle(bool paused) {
    _paused = paused;
    if (!external || _switching) return;
    if (paused) {
      _invalidate();
      _setState(ReaderState.unavailable);
      unawaited(SmartCard._sessions.run((_) => _close()));
    } else {
      unawaited(SmartCard._pollCcidOnce());
    }
  }

  Future<void> _close() async {
    final reader = _reader;
    _slotGeneration = null;
    final events = _events;
    _events = null;
    await events?.cancel();
    final card = SmartCard._ccidCard;
    SmartCard._ccidCard = null;
    if (!await SmartCard._disconnectCcidCard(card)) {
      SmartCard._connectionQuarantined = true;
    }
    try {
      await reader?.close();
    } catch (error) {
      log.w('Failed to close external reader', error: error);
    } finally {
      _reader = null;
    }
  }

  void _list(List<String> readers) {
    final names =
        readers
            .where((name) => !name.toLowerCase().contains('canokey'))
            .toList()
          ..sort();
    if (listEquals(names, _names)) return;
    _names = List.unmodifiable(names);
    notifyListeners();
  }

  Future<void> _sync() async {
    final name = selected;
    if (name == null || _paused || _opening) return;
    if (!_names.contains(name)) {
      if (_state != ReaderState.unavailable) _removed();
      return;
    }
    if (_reader != null || _state != ReaderState.unavailable) return;
    _opening = true;
    final epoch = _epoch;
    try {
      final reader = await Ccid().openReader(name);
      if (_epoch != epoch || _paused) {
        await reader.close();
        return;
      }
      _reader = reader;
      _events = reader.statusStream.listen(
        (status) {
          if (!identical(_reader, reader) ||
              _paused ||
              _switching ||
              selected != name) {
            return;
          }
          if (status.state == CcidSlotState.unavailable) {
            _removed();
            return;
          }
          if (_slotGeneration == status.generation) return;
          _slotGeneration = status.generation;
          _invalidate();
          final token = _epoch;
          _setState(switch (status.state) {
            CcidSlotState.present ||
            CcidSlotState.probing => ReaderState.reading,
            CcidSlotState.absent => ReaderState.waiting,
            _ => ReaderState.failed,
          });
          void applyStatus() {
            unawaited(
              SmartCard._sessions.run((_) async {
                if (token != _epoch) return;
                final old = SmartCard._ccidCard;
                SmartCard._ccidCard = null;
                if (!await SmartCard._disconnectCcidCard(old)) {
                  SmartCard._connectionQuarantined = true;
                  _setState(ReaderState.failed);
                  return;
                }
                if (!status.cardPresent || token != _epoch) return;
                await SmartCard._connectCcid(name, token, reader: reader);
              }),
            );
          }

          // CryptoTokenKit can report a valid card while other insertion
          // probes are still selecting applets. Invalidate removals immediately.
          if (status.cardPresent &&
              defaultTargetPlatform == TargetPlatform.macOS) {
            _settle = Timer(const Duration(milliseconds: 450), applyStatus);
          } else {
            applyStatus();
          }
        },
        onError: (Object error) {
          if (identical(_reader, reader) && !_switching) _removed();
        },
      );
    } catch (error) {
      if (_epoch == epoch) {
        _setState(
          SmartCard._isUsbPermissionDenied(error)
              ? ReaderState.denied
              : ReaderState.failed,
        );
      }
    } finally {
      _opening = false;
    }
  }

  void _removed() {
    _invalidate();
    _setState(ReaderState.unavailable);
    unawaited(SmartCard._sessions.run((_) => _close()));
  }
}
