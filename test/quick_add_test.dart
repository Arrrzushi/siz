import 'package:flutter_test/flutter_test.dart';
import 'package:siz/engine/money.dart';
import 'package:siz/engine/quick_add.dart';

const flat = [
  Named('a', 'Aanya'),
  Named('k', 'Kabir'),
  Named('m', 'Meera'),
  Named('r', 'Rohan'),
];
final now = DateTime(2026, 12, 18, 20); // a Friday

QuickBill read(String line, {List<Named> people = flat, Currency currency = Currency.inr}) =>
    readQuickBill(line, people: people, me: 'a', currency: currency, now: now);

void main() {
  test('the example everybody will copy', () {
    final b = read('Blinkit 1246 split 4, Meera paid');
    expect(b.title, 'Blinkit');
    expect(b.amount, 124600);
    expect(b.payer, 'm');
    expect(b.people, ['a', 'k', 'm', 'r']);
    expect(b.ready, isTrue);
  });

  test('only a name and a number means I paid, for everyone', () {
    final b = read('gas cylinder 903');
    expect((b.title, b.amount, b.payer), ('Gas cylinder', 90300, 'a'));
    expect(b.people.length, 4);
    expect(b.saidPayer, isFalse);
  });

  for (final (line, title, amount) in const [
    ('momos ₹600', 'Momos', 60000),
    ('₹600 momos', 'Momos', 60000),
    ('momos Rs. 1,240.50', 'Momos', 124050),
    ('momos 1,240.5 rs', 'Momos', 124050),
    ('rent 48k', 'Rent', 4800000),
    ('rent 1.5k', 'Rent', 150000),
    ('2 pizzas 890', '2 pizzas', 89000),
    ('3 pizzas Rs 890 and 2 cokes', '3 pizzas and 2 cokes', 89000),
    ('Wi-Fi 1179/-', 'Wi-Fi', 117900),
    ('चाय 60', 'चाय', 6000),
    ('7up 40', '7up', 4000),
  ]) {
    test('"$line" is $title at $amount', () {
      final b = read(line);
      expect((b.title, b.amount, b.problem), (title, amount, null));
    });
  }

  test('who paid, however it is put', () {
    for (final line in [
      'dinner 900 paid by kabir',
      'dinner 900 by Kabir',
      'Kabir paid 900 dinner',
      'dinner 900, kab paid',
    ]) {
      final b = read(line);
      expect((b.payer, b.title, b.amount), ('k', 'Dinner', 90000), reason: line);
    }
    expect(read('dinner 900 I paid').payer, 'a');
  });

  test('who is in it', () {
    expect(read('momos 600 with kabir').people, ['a', 'k']);
    expect(read('momos 600 with kabir, meera paid').people, ['a', 'k', 'm']);
    expect(read('momos 600 for kabir and rohan').people, ['k', 'r']);
    expect(read('beer 900 not meera').people, ['a', 'k', 'r']);
    expect(read('beer 900 without meera & rohan').people, ['a', 'k']);
    expect(read('beer 900 split with kabir, rohan').people, ['a', 'k', 'r']);
    expect(read('beer 900 with everyone').people.length, 4);
  });

  test('a count that cannot be settled asks instead of guessing', () {
    expect(read('beer 900 split 3').problem, contains('between whom'));
    expect(read('beer 900 split 3').ready, isFalse);
    expect(read('beer 900 split 9').problem, contains('Only 4'));
    expect(read('beer 900 split 3 with kabir').problem, contains('2 people, not 3'));
    expect(read('beer 900 split 3 with kabir and meera').problem, isNull);
    expect(read('beer 900/4').people.length, 4);
    expect(read('beer 900, 4 ways').amount, 90000);
  });

  test('which day', () {
    expect(read('milk 60 yesterday').on.day, 17);
    expect(read('milk 60 on monday').on.day, 14);
    expect(read('milk 60 last friday').on.day, 11);
    expect(read('milk 60 on 2 dec').on.day, 2);
    expect(read('milk 60 30th december').on.year, 2025, reason: 'bills are never in the future');
    expect(read('milk 60 on 31 feb').problem, contains('no 31 feb'));
    expect(read('milk 60 yesterday').title, 'Milk');
  });

  test('bills that come round', () {
    expect(read('rent 48000 every month').every, Every.month);
    expect(read('maid 600 weekly').every, Every.week);
    expect(read('rent 48000 every month').title, 'Rent');
  });

  test('a note in quotes goes on in biro', () {
    final b = read('Blinkit 1246 "Kabir ate the chips"');
    expect((b.note, b.title), ('Kabir ate the chips', 'Blinkit'));
  });

  test('unfinished lines are quiet, not wrong', () {
    expect(read('').problem, isNull);
    expect(read('blin').amount, isNull);
    expect(read('blin').problem, isNull);
    expect(read('0 nothing').ready, isFalse);
    expect(read('milk 99999999999999').problem, contains('not one SIZ can read'));
  });

  test('two people with the same start of a name', () {
    const twins = [Named('1', 'Rohan'), Named('2', 'Rohit'), Named('3', 'Roh')];
    QuickBill r(String l) =>
        readQuickBill(l, people: twins, me: '1', currency: Currency.inr, now: now);
    expect(r('tea 40 rohit paid').payer, '2');
    expect(r('tea 40 roh paid').payer, '3');
    expect(r('tea 40 with rohi').people, ['1', '2']);
  });

  test('marks line up with what was typed', () {
    const line = 'Blinkit 1246 split 4, Meera paid';
    final b = read(line);
    String at(MarkKind k) {
      final m = b.marks.firstWhere((m) => m.kind == k);
      return line.substring(m.start, m.end);
    }

    expect(at(MarkKind.amount), '1246');
    expect(at(MarkKind.people), 'split 4');
    expect(at(MarkKind.payer), 'Meera paid');
  });

  test('yen has no small change', () {
    expect(read('ramen ¥980', currency: Currency.jpy).amount, 980);
    expect(read('ramen 980.5', currency: Currency.jpy).problem, isNotNull);
  });
}
