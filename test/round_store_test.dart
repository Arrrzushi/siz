import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siz/data/byte_store_base.dart';
import 'package:siz/data/device_box.dart';
import 'package:siz/data/flat_repository.dart';
import 'package:siz/data/local_repository.dart';
import 'package:siz/engine/money.dart';
import 'package:siz/engine/quick_add.dart' show Every;
import 'package:siz/engine/split.dart';
import 'package:siz/models/models.dart';
import 'package:siz/state/flat_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DateTime clock;
  late FlatStore store;
  late LocalRepository home;
  const ids = ['a', 'b', 'c'];

  /// Days are kept in UTC inside the app, so compare the date and not the hour.
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> settle() async {
    for (var i = 0; i < 4; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    clock = DateTime(2026, 12, 18, 10);
    home = LocalRepository();
    store = FlatStore(
      home: home,
      sampleRepository: () => LocalRepository(slot: 'sample'),
      clock: () => clock,
    );
    await settle();
    await store.createFlat(
      name: 'Shanti',
      enamel: 'butter',
      currency: Currency.inr,
      mates: [
        for (final (i, n) in ['Aanya', 'Ben', 'Chitra'].indexed)
          Flatmate(id: ids[i], name: n, tint: i),
      ],
      me: 'a',
    );
    await settle();
  });

  Repeat rent({bool ask = false, DateTime? next}) => Repeat(
    id: 'rent',
    title: 'Rent',
    amount: 3000000,
    paidBy: 'a',
    people: ids,
    mode: SplitMode.equal,
    values: const {},
    every: Every.month,
    day: 1,
    next: next ?? DateTime(2027),
    ask: ask,
  );

  Future<void> wake() async {
    store.wake();
    await settle();
  }

  group('bills that come round', () {
    test('go up by themselves on the day, once', () async {
      await store.saveRepeat(rent());
      await wake();
      expect(store.data.bills, isEmpty);
      clock = DateTime(2027, 1, 1, 8);
      await wake();
      await wake();
      expect([for (final b in store.data.bills) b.id], ['rent_2027-01-01']);
      expect(store.data.bills.single.repeatOf, 'rent');
      expect(day(store.data.repeats.single.next), DateTime(2027, 2));
    });

    test('catch up after a long time away', () async {
      await store.saveRepeat(rent());
      clock = DateTime(2027, 3, 12);
      await wake();
      expect(
        {for (final b in store.data.bills) b.id},
        {'rent_2027-01-01', 'rent_2027-02-01', 'rent_2027-03-01'},
      );
    });

    test('two phones turning over at once make one bill, not two', () async {
      await store.saveRepeat(rent());
      clock = DateTime(2027, 1, 1, 8);
      final other = FlatStore(
        home: home,
        sampleRepository: () => LocalRepository(slot: 'sample'),
        clock: () => clock,
      );
      store.wake();
      other.wake();
      await settle();
      expect(store.data.bills.length, 1);
    });

    test('ask for the amount when it changes, and move on once filled in', () async {
      await store.saveRepeat(rent(ask: true, next: DateTime(2026, 12, 18)));
      await wake();
      expect(store.data.bills, isEmpty);
      expect(store.slips.single.id, 'rent');
      await store.putUp(store.readLine('Rent 31000'), id: 'x', from: store.slips.single);
      await settle();
      expect(store.slips, isEmpty);
      expect(store.data.bills.single.amount, 3100000);
      expect(day(store.data.repeats.single.next), DateTime(2027));
      expect(store.data.repeats.single.amount, 3100000, reason: 'remembers last time');
    });

    test('ask instead of charging somebody who moved out', () async {
      await store.saveRepeat(rent(next: DateTime(2026, 12, 20)));
      await store.removeMate(store.flat.mate('c'));
      clock = DateTime(2026, 12, 20, 9);
      await wake();
      expect(store.data.bills, isEmpty);
      expect(store.slips.single.id, 'rent');
    });

    test('can be skipped once, and the skip taken back', () async {
      await store.saveRepeat(rent(ask: true, next: DateTime(2026, 12, 18)));
      await settle();
      final undo = await store.skipRound(store.slips.single);
      await settle();
      expect(store.slips, isEmpty);
      await undo();
      await settle();
      expect(store.slips.single.id, 'rent');
    });
  });

  group('from one line', () {
    test('the shopping that made the bill leaves the list, and undo returns it', () async {
      for (final n in ['Milk', 'Eggs', 'Soap']) {
        await store.addShopping(n);
        await settle();
      }
      for (final n in ['Milk', 'Eggs']) {
        await store.toggleBought(store.data.shopping.firstWhere((i) => i.name == n));
        await settle();
      }
      final bought = store.data.shopping.where((i) => i.bought).toList();
      final (bill, undo) = await store.putUp(
        store.readLine('Groceries 240, Ben paid'),
        id: 'g',
        bought: bought,
      );
      await settle();
      expect(bill.items, unorderedEquals(['Milk', 'Eggs']));
      expect(bill.paidBy, 'b');
      expect([for (final i in store.data.shopping) i.name], ['Soap']);
      await undo();
      await settle();
      expect(store.data.bills, isEmpty);
      expect(store.data.shopping.length, 3);
    });

    test('"every month" starts a repeat, and undo stops it', () async {
      final (_, undo) = await store.putUp(store.readLine('Wi-Fi 1179 every month'), id: 'w');
      await settle();
      expect(store.data.repeats.single.title, 'Wi-Fi');
      expect(day(store.data.repeats.single.next), DateTime(2027, 1, 18));
      await undo();
      await settle();
      expect(store.data.repeats, isEmpty);
      expect(store.data.bills, isEmpty);
    });

    test('an uneven split is remembered for the same name only', () async {
      final like = await store.saveBill(
        title: 'Cook',
        amount: 10000,
        paidBy: 'a',
        on: clock,
        mode: SplitMode.percent,
        people: ids,
        values: {'a': 5000, 'b': 3000, 'c': 2000},
      );
      await settle();
      expect(store.usuals().first.title, 'Cook');
      final again = store.draft(store.readLine('Cook 200'), id: '1', like: like)!;
      expect(again.shares, {'a': 10000, 'b': 6000, 'c': 4000});
      final other = store.draft(store.readLine('Cake 300'), id: '2', like: like)!;
      expect(other.shares.values, everyElement(10000));
    });
  });

  group('on this phone only', () {
    test('photos, where they hang and the mute survive a restart', () async {
      final bytes = MemoryByteStore();
      final box = DeviceBox(bytes);
      await box.open();
      const photo = Photo(id: 'p', flat: 'f', width: 4, height: 3);
      await box.add(
        photo,
        Uint8List.fromList([1, 2, 3]),
        spot: const Spot(id: 'photo_p', x: .3, y: .4, tilt: 0, z: 2),
      );
      await box.caption('p', 'Goa');
      box.quiet = true;
      box.markMonth('f', '2026-11');
      await settle();
      final again = DeviceBox(bytes);
      await again.open();
      expect(again.prints('f').single.caption, 'Goa');
      expect(again.spots['photo_p']?.x, .3);
      expect(again.quiet, isTrue);
      expect(again.readMonth('f'), '2026-11');

      final undo = await again.remove('p');
      expect(await bytes.read('p'), isNull);
      await undo();
      expect(await bytes.read('p'), [1, 2, 3]);
      await again.forget('f');
      expect(again.prints('f'), isEmpty);
      expect(await bytes.read('p'), isNull);
    });

    test('moving a photo never reaches the shared flat', () async {
      await store.device.add(
        Photo(id: 'p', flat: store.flat.id, width: 4, height: 3),
        Uint8List(1),
      );
      await store.place(const [
        Spot(id: 'photo_p', x: .5, y: .5, tilt: 0, z: 1),
        Spot(id: 'note', x: .2, y: .2, tilt: 0, z: 2),
      ]);
      await settle();
      expect(store.data.door.keys, ['note']);
      expect(store.spots.keys, containsAll(['note', 'photo_p']));
    });
  });

  test('the month receipt waits on the door until it is read', () async {
    for (var i = 0; i < 3; i++) {
      await store.saveBill(
        title: 'Bill $i',
        amount: 900,
        paidBy: 'a',
        on: DateTime(2026, 11, 3 + i),
        mode: SplitMode.equal,
        people: ids,
      );
      await settle();
    }
    expect(store.unreadMonth?.total, 2700);
    store.sawMonth(DateTime(2026, 11));
    expect(store.unreadMonth, isNull);
  });

  test('a repository that came from version 2 still opens', () async {
    final s = await home.watch().first;
    final json = (s as FridgeReady).data.flat.toJson()..remove('finish');
    expect(Flat.fromJson(json).finish, 'gloss');
  });
}
