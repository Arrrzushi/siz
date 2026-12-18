import 'package:flutter_test/flutter_test.dart';
import 'package:siz/engine/money.dart';
import 'package:siz/engine/upi.dart';
import 'package:siz/engine/invite_code.dart';

void main() {
  group('formatting', () {
    test('groups rupees the Indian way', () {
      expect(formatMoney(12486050, Currency.inr), '₹1,24,860.50');
      expect(formatMoney(100000000000, Currency.inr), '₹1,00,00,00,000');
      expect(formatMoney(99900, Currency.inr), '₹999');
      expect(formatMoney(100000, Currency.inr), '₹1,000');
    });
    test('groups other currencies in threes', () {
      expect(formatMoney(123456789, Currency.usd), r'$1,234,567.89');
      expect(formatMoney(1234567, Currency.jpy), '¥1,234,567');
    });
    test('handles exact, negative and receipt styles', () {
      expect(formatMoney(31000, Currency.inr, exact: true), '₹310.00');
      expect(formatMoney(-5, Currency.inr), '-₹0.05');
      expect(formatMoney(31000, Currency.inr, receipt: true), 'Rs 310');
      expect(formatMoney(31000, Currency.inr, symbol: false), '310');
    });
  });

  group('parsing', () {
    test('never goes through a double', () {
      expect(parseMoney('1.15', Currency.usd), 115);
      expect(parseMoney('0.29', Currency.inr), 29);
      expect(parseMoney('1,24,860.5', Currency.inr), 12486050);
      expect(parseMoney('₹ 99', Currency.inr), 9900);
      expect(parseMoney('.5', Currency.inr), 50);
      expect(parseMoney('7.', Currency.inr), 700);
    });
    test('turns away what it cannot represent', () {
      for (final bad in ['', '.', 'abc', '1.234', '-4', '1.2.3', '1000000000']) {
        expect(parseMoney(bad, Currency.inr), isNull, reason: bad);
      }
      expect(parseMoney('10.5', Currency.jpy), isNull);
    });
    test('reads back everything it prints', () {
      for (final c in Currency.values) {
        for (final v in [1, 9, 10, 99, 100, 101, 12345, 99999999999]) {
          if (v ~/ c.unit > maxWholeUnits) continue;
          expect(parseMoney(formatMoney(v, c), c), v);
        }
      }
    });
  });

  group('UPI', () {
    test('builds a link with paise and encoded spaces', () {
      final link = upiLink(
        payeeId: 'meera@okbank',
        payeeName: 'Meera N',
        amount: 124005,
        currency: Currency.inr,
        note: 'Blinkit & milk',
      );
      expect(
        link.toString(),
        'upi://pay?pa=meera@okbank&pn=Meera%20N&am=1240.05&cu=INR'
        '&tn=Blinkit%20%26%20milk',
      );
    });
    test('is not offered without a valid ID or outside rupees', () {
      Uri? go(String id, Currency c) => upiLink(
        payeeId: id,
        payeeName: 'A',
        amount: 100,
        currency: c,
        note: '',
      );
      expect(go('not an id', Currency.inr), isNull);
      expect(go('a@b&am=1', Currency.inr), isNull);
      expect(go('meera@okbank', Currency.usd), isNull);
    });
  });

  group('invite codes', () {
    test('round trip through the QR text and through typing', () {
      for (var i = 0; i < 200; i++) {
        final code = newInviteCode();
        expect(readInviteCode(inviteQrText(code)), code);
        expect(readInviteCode(showInviteCode(code).toLowerCase()), code);
      }
    });
    test('rejects anything else', () {
      expect(readInviteCode('https://example.com'), isNull);
      expect(readInviteCode('ABC'), isNull);
      expect(readInviteCode('OOOOOOOO'), isNull);
    });
  });
}
