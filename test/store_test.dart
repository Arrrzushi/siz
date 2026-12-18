import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siz/data/flat_repository.dart';
import 'package:siz/data/local_repository.dart';
import 'package:siz/engine/money.dart';
import 'package:siz/engine/split.dart';
import 'package:siz/models/models.dart';
import 'package:siz/state/flat_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DateTime clock;
  late FlatStore store;
  const ids = ['a', 'b', 'c'];

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    clock = DateTime(2026, 12, 18, 10);
    store = FlatStore(
      home: LocalRepository(),
      sampleRepository: () => LocalRepository(slot: 'sample'),
      clock: () => clock,
    );
    await settle();
    await store.createFlat(
      name: 'Shanti',
      enamel: 'butter',
      currency: Currency.inr,
      mates: [
        for (final (i, id) in ids.indexed)
          Flatmate(id: id, name: id.toUpperCase(), tint: i),
      ],
      me: 'a',
    );
    await settle();
  });

  Future<Bill> bill(String payer, int amount, [List<String> who = ids]) async {
    final b = await store.saveBill(
      title: 'Bill',
      amount: amount,
      paidBy: payer,
      on: clock,
      mode: SplitMode.equal,
      people: who,
    );
    await settle();
    return b;
  }

  Bill fresh(Bill b) => store.data.bills.firstWhere((x) => x.id == b.id);

  test('starts empty, then survives a restart', () async {
    await bill('a', 30000);
    final again = LocalRepository();
    final s = await again.watch().first;
    expect(s, isA<FridgeReady>());
    expect((s as FridgeReady).data.bills.single.amount, 30000);
    expect(s.data.flat.name, 'Shanti');
  });

  test('tearing a stub pays exactly that share, and undo brings it back', () async {
    final b = await bill('b', 30000);
    expect(store.data.balances, {'a': -10000, 'b': 20000, 'c': -10000});
    final undo = await store.tearStub(fresh(b));
    await settle();
    expect(store.data.balances, {'a': 0, 'b': 10000, 'c': -10000});
    expect(fresh(b).open.keys, ['c']);
    await undo!();
    await settle();
    expect(store.data.balances['a'], -10000);
    expect(fresh(b).open.keys, ['a', 'c']);
  });

  test('the payer tearing the stub marks everyone as paid', () async {
    final b = await bill('a', 30000);
    await store.tearStub(fresh(b));
    await settle();
    expect(fresh(b).isSettled, isTrue);
    expect(store.data.payments.length, 2);
    expect(store.data.balances.values, everyElement(0));
  });

  test('settling up with netted payments clears every receipt', () async {
    final one = await bill('a', 30000);
    final two = await bill('b', 60000);
    // a +200 -200 = 0, b -100 +400 = 300, c -100 -200 = -300.
    expect(store.data.plan.length, 1);
    final t = store.data.plan.single;
    final undo = await store.recordPayment(t.from, t.to, t.amount);
    await settle();
    expect(fresh(one).isSettled, isTrue);
    expect(fresh(two).isSettled, isTrue);
    await undo!();
    await settle();
    expect(fresh(one).open.length, 2);
    expect(store.data.payments, isEmpty);
  });

  test('deleting a bill takes its payments with it', () async {
    final b = await bill('b', 30000);
    await store.tearStub(fresh(b));
    await settle();
    final undo = await store.deleteBill(fresh(b));
    await settle();
    expect(store.data.payments, isEmpty);
    expect(store.data.balances.values, everyElement(0));
    await undo();
    await settle();
    expect(store.data.balances['a'], 0);
    expect(store.data.balances['c'], -10000);
  });

  test('a flipped chore passes to the next person the day after', () async {
    await store.saveChore(
      name: 'Bins',
      art: 'bin',
      points: 2,
      everyDays: 7,
      people: ids,
      due: clock,
    );
    await settle();
    expect(store.data.chores.single.turn, 'a');
    await store.flipChore(store.data.chores.single);
    await settle();
    expect(store.data.chores.single.isDone, isTrue);
    expect(store.data.effort.single.points, 2);

    // Flipping back on the same day takes the points away again.
    await store.flipChore(store.data.chores.single);
    await settle();
    expect(store.data.effort, isEmpty);

    await store.flipChore(store.data.chores.single);
    await settle();
    clock = DateTime(2026, 12, 19, 8);
    store.wake();
    await settle();
    await settle();
    final c = store.data.chores.single;
    expect(c.isDone, isFalse);
    expect(c.turn, 'b');
    expect(c.due, DateTime.utc(2026, 12, 25));
  });

  test('someone with money outstanding cannot be removed', () async {
    await bill('a', 30000, ['a', 'b']);
    expect(store.canRemove(store.flat.mate('b')), isFalse);
    expect(store.canRemove(store.flat.mate('c')), isTrue);
    await store.removeMate(store.flat.mate('c'));
    await settle();
    expect(store.flat.mates.length, 2);
    expect(store.flat.mate('c').name, 'C');
  });

  test('the sample flat never touches the real one', () async {
    await bill('a', 30000);
    await store.openSample(
      FlatData(
        flat: const Flat(
          id: 's',
          name: 'Sample',
          enamel: 'pink',
          currency: Currency.inr,
          sample: true,
          everyone: [Flatmate(id: 'z', name: 'Z', tint: 0)],
        ),
      ),
      me: 'z',
    );
    await settle();
    expect(store.flat.name, 'Sample');
    await store.closeSample();
    await settle();
    expect(store.flat.name, 'Shanti');
    expect(store.data.bills.length, 1);
  });
}
