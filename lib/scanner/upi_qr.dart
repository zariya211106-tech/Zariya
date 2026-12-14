import 'package:zariya_contracts/zariya_contracts.dart';

/// "name@bank", e.g. "sharma.store-1@okaxis".
final _vpaPattern = RegExp(r'^[a-zA-Z0-9._-]{2,256}@[a-zA-Z][a-zA-Z0-9.-]{1,63}$');

/// The name comes from the QR code and is read aloud, so it must not be endless.
const _maxNameLength = 60;

/// Reads a UPI payment QR code (`upi://pay?pa=shop@bank&pn=Shop%20Name&…`).
/// Returns null if [text] is anything else.
Payee? parseUpiQr(String text) {
  final raw = text.trim();
  final queryStart = raw.indexOf('?');
  if (queryStart < 0) return null;
  final address = raw.substring(0, queryStart).toLowerCase();
  if (address != 'upi://pay' && address != 'upi://pay/') return null;

  final fields = <String, String>{};
  for (final pair in raw.substring(queryStart + 1).split('&')) {
    final equals = pair.indexOf('=');
    if (equals <= 0) continue;
    fields.putIfAbsent(
      pair.substring(0, equals).toLowerCase(),
      () => _decode(pair.substring(equals + 1)),
    );
  }

  final vpa = fields['pa']?.trim() ?? '';
  if (!_vpaPattern.hasMatch(vpa)) return null;
  final name = _cleanName(fields['pn'] ?? '');
  return Payee(vpa: vpa, name: name.isEmpty ? vpa : name, rawQr: raw);
}

/// Printed codes are often badly encoded ("100% Cotton"); use such text as it is.
String _decode(String value) {
  try {
    return Uri.decodeQueryComponent(value);
  } on ArgumentError {
    return value;
  } on FormatException {
    return value;
  }
}

String _cleanName(String name) {
  final clean = name.replaceAll(RegExp(r'[\s\x00-\x1F\x7F]+'), ' ').trim();
  if (clean.runes.length <= _maxNameLength) return clean;
  return String.fromCharCodes(clean.runes.take(_maxNameLength)).trim();
}
