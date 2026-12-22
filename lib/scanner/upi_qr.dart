import 'package:zariya_contracts/zariya_contracts.dart';

/// "name@bank", e.g. "sharma.store-1@okaxis".
final _vpaPattern = RegExp(r'^[a-zA-Z0-9._-]{2,256}@[a-zA-Z][a-zA-Z0-9.-]{1,63}$');

/// The name comes from the QR code and is read aloud, so it must not be endless.
const _maxNameLength = 60;

/// Reads a UPI payment QR code (`upi://pay?pa=shop@bank&pn=Shop%20Name&…`).
/// Returns null if [text] is anything else.
Payee? parseUpiQr(String text) {
  final fields = _upiFields(text);
  if (fields == null) return null;
  final vpa = fields['pa']?.trim() ?? '';
  if (!_vpaPattern.hasMatch(vpa)) return null;
  final name = _cleanName(fields['pn'] ?? '');
  return Payee(vpa: vpa, name: name.isEmpty ? vpa : name, rawQr: text.trim());
}

/// Largest amount accepted from a QR code. Anything above is ignored and typed in by hand.
const maxQrRupees = 1000000;

/// The amount a UPI QR code asks for (`am=10000.00`), or null if it has none, or one that
/// isn't a plain positive amount of at most [maxQrRupees].
Money? upiQrAmount(String? text) {
  if (text == null) return null;
  final am = _upiFields(text)?['am']?.trim() ?? '';
  final match = RegExp(r'^(\d{1,7})(?:\.(\d{1,2}))?$').firstMatch(am);
  if (match == null) return null;
  final rupees = int.parse(match.group(1)!);
  final paise = int.parse((match.group(2) ?? '0').padRight(2, '0'));
  final total = rupees * 100 + paise;
  if (total == 0 || total > maxQrRupees * 100) return null;
  return Money(total);
}

/// The query fields of a `upi://pay?…` URI (keys lower-case, first one wins), or null.
Map<String, String>? _upiFields(String text) {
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
  return fields;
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
