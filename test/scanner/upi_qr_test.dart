import 'package:flutter_test/flutter_test.dart';
import 'package:zariya/scanner/upi_qr.dart';
import 'package:zariya_contracts/zariya_contracts.dart';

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

  test('reads the amount a QR code asks for', () {
    Money? amount(String am) => upiQrAmount('upi://pay?pa=dmart@okhdfc&pn=DMart&am=$am&cu=INR');
    expect(amount('10000'), Money.ofRupees(10000));
    expect(amount('10000.00'), Money.ofRupees(10000));
    expect(amount('49.5'), Money(4950));
    expect(amount('0.75'), Money(75));
  });

  test('no amount, or one that is not a plain positive amount, is typed in by hand', () {
    expect(upiQrAmount('upi://pay?pa=dmart@okhdfc&pn=DMart'), isNull);
    expect(upiQrAmount(null), isNull);
    expect(upiQrAmount('https://example.com/?am=100'), isNull);
    for (final am in ['', '0', '0.00', '-5', '1e3', '12.345', 'abc', '1,000', '1000001']) {
      expect(upiQrAmount('upi://pay?pa=dmart@okhdfc&am=$am'), isNull, reason: am);
    }
  });
}
