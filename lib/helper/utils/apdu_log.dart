import 'package:canokey_console/helper/utils/serial_number.dart';

const _hidden = '<redacted>';
const _applets = {
  'F000000000': 'Admin',
  'F043414E4F464944': 'FIDO USB',
  'A0000006472F0001': 'FIDO',
  'A0000005272101': 'OATH',
  'A000000308': 'PIV',
  'D27600012401': 'OpenPGP',
  'D2760000850101': 'NDEF',
};

// GetInfo and clientPIN.getPinRetries with protocol 1 or 2.
const _publicCtapReads = {'04', '06A201010201', '06A201020201'};
final _invalidHex = RegExp('[^0-9A-F]');

// Return the encoded envelope separately so masking data preserves both Lc
// and Le, including extended lengths. Never guess offsets on a malformed APDU.
({String prefix, String data, String le})? _parse(String hex) {
  if (hex.length.isOdd || hex.length < 8 || hex.contains(_invalidHex)) {
    return null;
  }
  if (hex.length <= 10 || (hex.length == 14 && hex.startsWith('00', 8))) {
    return (prefix: hex, data: '', le: '');
  }
  final extended = hex.startsWith('00', 8);
  final start = extended ? 14 : 10;
  if (hex.length < start) return null;
  final length = int.parse(hex.substring(8, start), radix: 16);
  final end = start + length * 2;
  if (length == 0 ||
      (hex.length != end && hex.length != end + (extended ? 4 : 2))) {
    return null;
  }
  return (
    prefix: hex.substring(0, start),
    data: hex.substring(start, end),
    le: hex.substring(end),
  );
}

/// One instance per serialized transport binding. No command or response
/// buffers are retained. The applet is diagnostic context, never authorization.
class ApduLog {
  ApduLog(this._write);
  final void Function(String) _write;
  String? _applet;
  bool _publicContinuation = false;
  bool _chained = false;
  bool _capabilityFile = false;

  Future<String> exchange(
    String command,
    Future<String?> Function() send,
  ) async {
    final hex = command.toUpperCase();
    final frame = _parse(hex);
    final header = frame == null ? '' : hex.substring(0, 8);
    final data = frame?.data ?? '';
    final chained =
        _chained || header.startsWith('10') || header.startsWith('90');
    final select = header == '00A40400' && !chained;
    final aid = select ? _applets[data] : null;
    final file = _applet == 'NDEF' && header == '00A4000C' && data.length == 4;
    final ctap =
        !chained &&
        header == '80100000' &&
        data.isNotEmpty &&
        (_applet == 'FIDO' || _applet == 'FIDO USB');
    final getResponse = header == '00C00000' || header == '80C00000';
    // A GET RESPONSE inherits visibility only from the immediately preceding
    // public response with SW=61xx on this binding.
    final visible =
        !chained &&
        (getResponse
            ? data.isEmpty && _publicContinuation
            : (ctap && _publicCtapReads.contains(data)) ||
                  _publicRead(header, data));
    _publicContinuation = false;
    _chained = header.startsWith('10') || header.startsWith('90');
    if (header.startsWith('00A404') || frame == null || chained) _applet = null;
    if (header.startsWith('00A4')) _capabilityFile = false;

    final body = switch (data) {
      '' => '',
      _ when chained => _hidden,
      _ when aid != null => data,
      _ when file => data,
      _ when ctap => _ctapCommand(data),
      _ => _commandData(header, data),
    };
    final shown = frame == null
        ? 'malformed $_hidden'
        : '${frame.prefix}$body${frame.le}';
    final label = select ? 'SELECT ${aid ?? "AID"}' : _applet;
    _write(
      'C-APDU: $shown (${command.length ~/ 2} bytes)${label == null ? "" : " [$label]"}',
    );
    final timer = Stopwatch()..start();
    final String response;
    try {
      response = await send() ?? (throw StateError('Transceive failed'));
    } catch (error) {
      _applet = null;
      _write('R-APDU: ${error.runtimeType} (${timer.elapsedMilliseconds} ms)');
      rethrow;
    }
    final reply = response.toUpperCase();
    if (reply.length < 4 || reply.length.isOdd || reply.contains(_invalidHex)) {
      _write('R-APDU: malformed $_hidden (${response.length} chars)');
      _applet = null;
      return response;
    }
    final sw = reply.substring(reply.length - 4);
    final payload = reply.substring(0, reply.length - 4);
    final success = sw == '9000';
    final more = sw.startsWith('61');
    if (success && select) _applet = aid;
    if (success && file) _capabilityFile = data == 'E103';
    _publicContinuation = visible && more;
    final result = switch (payload) {
      '' => '',
      _ when ctap && (success || more) => _ctapResponse(payload, visible),
      _ when visible && (success || more) => ' data=$payload',
      _
          when success &&
              _applet == 'Admin' &&
              header == '00430000' &&
              data.isEmpty =>
        ' data=${_passSlots(payload)}',
      _ when success && select && aid == 'OATH' =>
        ' data=${_oathFields(payload, selection: true)}',
      _
          when success &&
              select &&
              (payload == '5532465F5632' || payload == '4649444F5F325F30') =>
        ' data=$payload',
      _
          when success &&
              _applet == 'Admin' &&
              header == '00320000' &&
              data.isEmpty &&
              payload.length == 8 =>
        ' SN=${serialNumberToDecimal(payload)}',
      _ => ' $_hidden',
    };
    _write(
      'R-APDU: SW=$sw (${reply.length ~/ 2} bytes)$result ${timer.elapsedMilliseconds} ms',
    );
    return response;
  }

  String _commandData(String header, String data) {
    switch (_applet) {
      case 'Admin':
        if (header.startsWith('0044')) return _passWrite(data);
        if (header == '00120000' && data.length == 16) return data;
        if (header == '00500000' && data == '5245534554') return data;
      case 'PIV':
        if (header == '00CB3FFF' &&
            data.startsWith('5C') &&
            data.length <= 10) {
          return data; // GET DATA object identifier
        }
      case 'OpenPGP':
        if (header.startsWith('00A5') && data == '60045C027F21') return data;
        const lengths = {
          '00DA00C4': 1, // signature PIN policy
          '00DA00D6': 2, '00DA00D7': 2, '00DA00D8': 2, // touch policies
          '00DA0102': 1, // touch cache duration
          '00F20000': 3, // retry limits
        };
        if (lengths[header] == data.length ~/ 2) return data;
      case 'OATH':
        // INS 01 also carries raw HMAC challenges with P1=30 or 38.
        if (header == '00010000') return _oathFields(data, put: true);
        if (header.startsWith('00') &&
            _oathCommands.contains(header.substring(2, 4))) {
          return _oathFields(data);
        }
    }
    return _hidden;
  }

  bool _publicRead(String header, String data) {
    if (data.isNotEmpty) return false;
    return switch (_applet) {
      'Admin' => const {
        '00310000', '00310100', '00310200', // firmware, model, core revision
        '00410000', '00410100', '00420000', // storage and configuration
        '00110000', '00140000', '00460000', // SM2, NFC, keyboard layout
      }.contains(header),
      'PIV' => header == '00FD0000' || header == '00EE0100',
      'OpenPGP' => const {
        '00CA00C0',
        '00CA00C1',
        '00CA00C2',
        '00CA00C3',
        '00CA00C4',
        '00CA00D6', '00CA00D7', '00CA00D8', '00CA0102', // touch
        '00CA00DE',
      }.contains(header),
      'NDEF' => _capabilityFile && header.startsWith('00B0'),
      _ => false,
    };
  }
}

// Expose the CTAP command and leading public integer fields of canonical
// clientPIN, credentialManagement and authenticatorConfig maps, never their
// parameter maps, key agreement, PIN tokens or authentication parameters.
final _ctapPrefix = RegExp(
  r'^(?:06A[1-9]010[12]02[01][0-9A-F]|(?:0A|0D|41)A[1-9]01[01][0-9A-F])',
);
String _ctapCommand(String data) {
  final prefix = _ctapPrefix.firstMatch(data)?.group(0) ?? data.substring(0, 2);
  return prefix.length == data.length ? prefix : '$prefix$_hidden';
}

String _ctapResponse(String payload, bool visible) {
  final status = ' CTAP=${payload.substring(0, 2)}';
  if (payload.length == 2) return status;
  return visible ? '$status data=${payload.substring(2)}' : '$status $_hidden';
}

// INS 43 returns two slot descriptions. Only the OATH slot carries a name.
String _passSlots(String data) {
  final slots = StringBuffer();
  var i = 0;
  for (var slot = 0; slot < 2; slot++) {
    if (i + 2 > data.length) return _hidden;
    final type = data.substring(i, i + 2);
    slots.write(type);
    i += 2;
    if (type == '00' || type == '03') continue;
    if (type == '01' && i + 2 <= data.length) {
      final length = data.substring(i, i + 2);
      slots.write('$length$_hidden');
      i += 2 + int.parse(length, radix: 16) * 2;
    } else if (type != '02') {
      return _hidden;
    }
    if (i + 2 > data.length) return _hidden;
    final enter = data.substring(i, i + 2);
    if (enter != '00' && enter != '01') return _hidden;
    slots.write(enter);
    i += 2;
  }
  return i == data.length ? slots.toString() : _hidden;
}

String _passWrite(String data) {
  if (data == '00') return data;
  if (data.length < 4) return _hidden;
  final end = 4 + int.parse(data.substring(2, 4), radix: 16) * 2;
  if (data.startsWith('02') &&
      data.length == end + 2 &&
      const {'00', '01'}.contains(data.substring(end))) {
    return '${data.substring(0, 4)}$_hidden${data.substring(end)}';
  }
  return data.startsWith('0314') && data.length == 44
      ? '0314$_hidden'
      : _hidden;
}

const _oathCommands = {'02', '03', '04', '05', '55', 'A2', 'A3', 'A4'};
String _oathFields(String data, {bool selection = false, bool put = false}) {
  final fields = StringBuffer();
  var i = 0;
  while (i + 4 <= data.length) {
    final tag = data.substring(i, i + 2);
    final length = int.parse(data.substring(i + 2, i + 4), radix: 16);
    final end = i + 4 + length * 2;
    if (end > data.length ||
        !const {'71', '73', '74', '75', '79', '7A', '7B'}.contains(tag)) {
      break;
    }
    fields.write(data.substring(i, i + 4));
    if (selection &&
        ((tag == '79' && length == 3) || (tag == '7B' && length == 1))) {
      fields.write(data.substring(i + 4, end));
    } else if (put && tag == '73' && length > 2) {
      fields.write(data.substring(i + 4, i + 8));
      fields.write(_hidden);
    } else if (length > 0) {
      fields.write(_hidden);
    }
    i = end;
  }
  if (i < data.length) fields.write(_hidden);
  return fields.toString();
}
