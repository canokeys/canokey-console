// WebUSB is the only web transport. The native CCID plugin imports dart:ffi.
enum CcidSlotState { unknown, unavailable, absent, probing, present, mute }

abstract interface class CcidSlotStatus {
  CcidSlotState get state;
  int get generation;
  bool get cardPresent;
}

abstract interface class CcidReader {
  Stream<CcidSlotStatus> get statusStream;
  Future<CcidCard> connect();
  Future<void> close();
}

class Ccid {
  Future<List<String>> listReaders() async => const [];
  Future<CcidReader> openReader(String name) => throw UnsupportedError('CCID');
  Future<CcidCard> connect(String reader) => throw UnsupportedError('CCID');
}

abstract interface class CcidCard {
  String get reader;
  Future<String?> transceive(String capdu);
  Future<void> disconnect();
}
