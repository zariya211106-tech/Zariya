import 'package:flutter_test/flutter_test.dart';
import 'package:zariya/scanner/upi_qr.dart';

void main() {
  test('reads the payee of a UPI code', () {
    const raw = 'upi://pay?pa=sharma.store-1@okaxis&pn=Sharma%20General%20Store&mc=5411&cu=INR';
    final payee = parseUpiQr(raw)!;
    expect(payee.vpa, 'sharma.store-1@okaxis');
    expect(payee.name, 'Sharma General Store');
    expect(payee.rawQr, raw);
  });

  test('accepts the untidy codes found on real shop counters', () {
    expect(parseUpiQr(' UPI://PAY?PN=Tea+Stall&PA=tea@ybl\n')?.name, 'Tea Stall');
    expect(parseUpiQr('upi://pay?pa=tea@ybl&pn=Tea Stall')?.name, 'Tea Stall');
    expect(parseUpiQr('upi://pay?pa=tea%40ybl&pn=100% Cotton')?.name, '100% Cotton');
    expect(parseUpiQr('upi://pay?pa=tea@ybl&pn=%FF')?.name, '%FF');
    expect(parseUpiQr('upi://pay?pa=tea@ybl&pn=%E0%A4%9A%E0%A4%BE%E0%A4%AF')?.name, 'चाय');
  });

  test('without a name the UPI ID is used', () {
    expect(parseUpiQr('upi://pay?pa=tea@ybl')?.name, 'tea@ybl');
    expect(parseUpiQr('upi://pay?pa=tea@ybl&pn=%20')?.name, 'tea@ybl');
  });

  test('a name is one line of limited length', () {
    expect(parseUpiQr('upi://pay?pa=tea@ybl&pn=Tea%0A%0AStall')?.name, 'Tea Stall');
    expect(parseUpiQr('upi://pay?pa=tea@ybl&pn=${'a' * 500}')?.name.length, 60);
  });

  test('rejects everything else', () {
    for (final text in [
      '',
      'hello',
      'https://example.com/?pa=tea@ybl',
      'upi://mandate?pa=tea@ybl',
      'upi://pay',
      'upi://pay?pn=No%20Address',
      'upi://pay?pa=',
      'upi://pay?pa=not-an-address',
      'upi://pay?pa=two@at@signs',
    ]) {
      expect(parseUpiQr(text), isNull, reason: text);
    }
  });
}
