import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../data/flat_repository.dart';
import '../engine/chore_rota.dart' as rota;
import '../engine/money.dart';
import '../engine/split.dart';
import '../models/models.dart';

final _random = Random.secure();

String newId() => [
  for (var i = 0; i < 16; i++)
    '0123456789abcdefghijkmnpqrstuvwxyz'[_random.nextInt(34)],
].join();

typedef Undo = Future<void> Function();

/// The one place that changes the flat. Screens read [data] and call methods.
class FlatStore extends ChangeNotifier {
  FlatStore({
    required FlatRepository home,
    required FlatRepository Function() sampleRepository,
    DateTime Function()? clock,
  }) : _home = home,
       _sample = sampleRepository,
       _now = clock ?? DateTime.now,
       _repo = home {
    _listen();
  }

  final FlatRepository _home;
  final FlatRepository Function() _sample;
  final DateTime Function() _now;
  FlatRepository _repo;
  StreamSubscription<FridgeState>? _sub;

  FridgeState state = const FridgeLoading();

  /// The last write that did not go through, in words for the screen.
  String? problem;

  DateTime get now => _now();
  bool get isShared => _repo.isShared;
  bool get isSample => !identical(_repo, _home);

  FridgeReady? get _ready =>
      state is FridgeReady ? state as FridgeReady : null;
  FlatData get data => _ready!.data;
  bool get hasFlat => _ready != null;
  bool get offline => _ready?.offline ?? false;
  Flat get flat => data.flat;
  Currency get currency => flat.currency;
  String get me => _ready!.me;
  Flatmate get myself => flat.mate(me);

  void _listen() {
    _sub?.cancel();
    _sub = _repo.watch().listen((s) {
      state = s;
      notifyListeners();
      if (s is FridgeReady) unawaited(_turnOverChores());
    });
  }

  Future<void> _try(Future<void> Function() write) async {
    try {
      await write();
      if (problem != null) {
        problem = null;
        notifyListeners();
      }
    } on RepositoryException catch (e) {
      problem = e.message;
      notifyListeners();
    } catch (_) {
      problem = 'That change was not saved. Check the connection and try again.';
      notifyListeners();
    }
  }

  void dismissProblem() {
    problem = null;
    notifyListeners();
  }

  // Getting in and out -------------------------------------------------------

  Future<void> openSample(FlatData sample, {required String me}) async {
    final repo = _sample();
    await repo.create(sample, me: me);
    _repo = repo;
    _listen();
  }

  Future<void> closeSample() async {
    if (!isSample) return;
    final old = _repo;
    _repo = _home;
    state = const FridgeLoading();
    notifyListeners();
    _listen();
    await old.leave();
    await old.dispose();
  }

  Future<void> createFlat({
    required String name,
    required String enamel,
    required Currency currency,
    required List<Flatmate> mates,
    required String me,
    Map<String, Spot> door = const {},
  }) async {
    await _home.create(
      FlatData(
        flat: Flat(
          id: newId(),
          name: name,
          enamel: enamel,
          currency: currency,
          everyone: mates,
        ),
        door: door,
      ),
      me: me,
    );
    if (isSample) await closeSample();
  }

  Future<InviteLook> lookUpInvite(String code) => _home.lookUpInvite(code);

  Future<void> join(
    InviteLook look, {
    String? seatId,
    required String name,
  }) async {
    await _home.join(look, seatId: seatId, name: name);
    if (isSample) await closeSample();
  }

  Future<String> createInvite() => _repo.createInvite(flat);

  Future<void> leave() => isSample ? closeSample() : _repo.leave();

  // Bills --------------------------------------------------------------------

  Future<Bill> saveBill({
    String? id,
    required String title,
    required int amount,
    required String paidBy,
    required DateTime on,
    required SplitMode mode,
    required List<String> people,
    Map<String, int> values = const {},
    String note = '',
  }) async {
    final billId = id ?? newId();
    final old = data.bills.where((b) => b.id == billId).firstOrNull;
    final bill = Bill(
      id: billId,
      title: title.trim(),
      amount: amount,
      paidBy: paidBy,
      on: on,
      mode: mode,
      values: values,
      shares: splitBill(
        total: amount,
        mode: mode,
        people: people,
        values: values,
        turn: turnFromId(billId),
      ),
      note: note.trim(),
      createdAt: old?.createdAt ?? now,
    );
    await _try(() => _repo.commit([Put(Box.bills, billId, bill.toJson())]));
    return bill;
  }

  /// Removes the bill and any payments that were made against it.
  Future<Undo> deleteBill(Bill bill) async {
    final linked = data.payments.where((p) => p.billId == bill.id).toList();
    final spot = data.door['bill_${bill.id}'];
    await _try(
      () => _repo.commit([
        Drop(Box.bills, bill.id),
        for (final p in linked) Drop(Box.payments, p.id),
        if (spot != null) Drop(Box.door, spot.id),
      ]),
    );
    return () => _try(
      () => _repo.commit([
        Put(Box.bills, bill.id, bill.toJson()),
        for (final p in linked) Put(Box.payments, p.id, p.toJson()),
        if (spot != null) Put(Box.door, spot.id, spot.toJson()),
      ]),
    );
  }

  /// What tearing the stub means for the person holding the phone: their own
  /// share, or everything still owed to them if they paid the bill.
  Map<String, int> stubFor(Bill bill) {
    if (bill.paidBy == me) return bill.open;
    final mine = bill.open[me];
    return mine == null ? const {} : {me: mine};
  }

  Future<Undo?> tearStub(Bill bill) {
    final open = stubFor(bill);
    if (open.isEmpty) return Future.value(null);
    return _pay([
      for (final e in open.entries)
        Payment(
          id: newId(),
          from: e.key,
          to: bill.paidBy,
          amount: e.value,
          at: now,
          billId: bill.id,
        ),
    ]);
  }

  /// Records a settle-up payment that is not tied to one bill.
  Future<Undo?> recordPayment(String from, String to, int amount) => _pay([
    Payment(id: newId(), from: from, to: to, amount: amount, at: now),
  ]);

  Future<Undo?> _pay(List<Payment> payments) async {
    final after = FlatData(
      flat: flat,
      bills: data.bills,
      payments: [...data.payments, ...payments],
    ).balances;
    final touched = <Bill>[];
    for (final bill in data.bills) {
      final marks = <String, String>{};
      for (final who in bill.open.keys) {
        for (final p in payments) {
          // Paid directly, or both people are now square with the flat.
          final direct = p.billId == bill.id && p.from == who;
          final square = after[who] == 0 && after[bill.paidBy] == 0;
          if (direct || square) marks[who] = p.id;
        }
      }
      if (marks.isNotEmpty) {
        touched.add(bill.copyWith(cleared: {...bill.cleared, ...marks}));
      }
    }
    await _try(
      () => _repo.commit([
        for (final p in payments) Put(Box.payments, p.id, p.toJson()),
        for (final b in touched) Put(Box.bills, b.id, b.toJson()),
      ]),
    );
    return () => undoPayments({for (final p in payments) p.id});
  }

  Future<void> undoPayments(Set<String> ids) => _try(
    () => _repo.commit([
      for (final id in ids) Drop(Box.payments, id),
      for (final b in data.bills)
        if (b.cleared.values.any(ids.contains))
          Put(
            Box.bills,
            b.id,
            b.copyWith(
              cleared: {
                for (final e in b.cleared.entries)
                  if (!ids.contains(e.value)) e.key: e.value,
              },
            ).toJson(),
          ),
    ]),
  );

  // Chores -------------------------------------------------------------------

  Map<String, int> effortNow({String? without}) => rota.effortByPerson(
    flat.mates.map((m) => m.id),
    data.effort.map((e) => e.entry),
    now: now,
    headStart: {for (final m in flat.mates) m.id: m.headStart},
  ).map((id, done) {
    // Chores already on someone's plate count, so two in a row are unlikely.
    final waiting = data.chores
        .where((c) => !c.isDone && c.turn == id && c.id != without)
        .fold(0, (n, c) => n + c.points);
    return MapEntry(id, done + waiting);
  });

  Map<String, DateTime> lastDone(String choreId) {
    final result = <String, DateTime>{};
    for (final e in data.effort.where((e) => e.choreId == choreId)) {
      final seen = result[e.by];
      if (seen == null || e.at.isAfter(seen)) result[e.by] = e.at;
    }
    return result;
  }

  /// Who would get this chore next, and after that.
  List<String> comingTurns({
    String? choreId,
    required List<String> people,
    required int points,
    int count = 4,
  }) => people.isEmpty
      ? const []
      : rota.previewTurns(
          rota: people,
          effort: effortNow(without: choreId),
          lastDone: choreId == null ? const {} : lastDone(choreId),
          points: points,
          count: count,
          from: now,
        );

  Future<void> saveChore({
    String? id,
    required String name,
    required String art,
    required int points,
    required int everyDays,
    required List<String> people,
    required DateTime due,
  }) {
    final choreId = id ?? newId();
    final old = data.chores.where((c) => c.id == choreId).firstOrNull;
    final keepTurn = old != null && people.contains(old.turn);
    final chore = Chore(
      id: choreId,
      name: name.trim(),
      art: art,
      points: points,
      everyDays: everyDays,
      rota: people,
      turn: keepTurn
          ? old.turn
          : comingTurns(choreId: id, people: people, points: points).first,
      due: rota.dayOf(due),
      doneBy: old?.doneBy,
      doneAt: old?.doneAt,
    );
    return _try(
      () => _repo.commit([Put(Box.chores, choreId, chore.toJson())]),
    );
  }

  Future<Undo> deleteChore(Chore chore) async {
    final spot = data.door['chore_${chore.id}'];
    await _try(
      () => _repo.commit([
        Drop(Box.chores, chore.id),
        if (spot != null) Drop(Box.door, spot.id),
      ]),
    );
    return () => _try(
      () => _repo.commit([
        Put(Box.chores, chore.id, chore.toJson()),
        if (spot != null) Put(Box.door, spot.id, spot.toJson()),
      ]),
    );
  }

  String _effortId(Chore c) =>
      '${c.id}_${rota.dayOf(c.due).toIso8601String().substring(0, 10)}';

  /// Flips a chore magnet. Credit goes to whoever's turn it was unless [by]
  /// says otherwise.
  Future<void> flipChore(Chore chore, {String? by}) {
    if (chore.isDone && by == null) {
      return _try(
        () => _repo.commit([
          Put(Box.chores, chore.id, chore.copyWith(clearDone: true).toJson()),
          Drop(Box.effort, _effortId(chore)),
        ]),
      );
    }
    final who = by ?? chore.turn;
    final id = _effortId(chore);
    final effort = Effort(
      id: id,
      choreId: chore.id,
      by: who,
      points: chore.points,
      at: now,
    );
    return _try(
      () => _repo.commit([
        Put(
          Box.chores,
          chore.id,
          chore.copyWith(doneBy: who, doneAt: now).toJson(),
        ),
        Put(Box.effort, id, effort.toJson()),
      ]),
    );
  }

  bool _turning = false;

  /// Moves finished chores on to the next person once their day is over.
  Future<void> _turnOverChores() async {
    if (_turning || !hasFlat) return;
    final ready = data.chores.where(
      (c) =>
          c.isDone &&
          rota.shouldTurnOver(due: c.due, doneOn: c.doneAt!, now: now),
    );
    if (ready.isEmpty) return;
    _turning = true;
    try {
      final effort = effortNow();
      final changes = <Change>[];
      for (final c in ready) {
        if (c.everyDays == 0) {
          changes
            ..add(Drop(Box.chores, c.id))
            ..add(Drop(Box.door, 'chore_${c.id}'));
          continue;
        }
        var due = rota.nextDue(
          due: c.due,
          doneOn: c.doneAt!,
          everyDays: c.everyDays,
        );
        // Nobody opened the app for a while: land on a day that is still ahead.
        while (due.isBefore(rota.dayOf(now))) {
          due = rota.addDays(due, c.everyDays);
        }
        final who = rota.nextTurn(
          rota: c.rota,
          effort: effort,
          lastDone: lastDone(c.id),
        );
        effort[who] = (effort[who] ?? 0) + c.points;
        changes.add(
          Put(
            Box.chores,
            c.id,
            c.copyWith(turn: who, due: due, clearDone: true).toJson(),
          ),
        );
      }
      await _try(() => _repo.commit(changes));
    } finally {
      _turning = false;
    }
  }

  /// Call when the app comes back to the front: the day may have changed.
  void wake() {
    if (!hasFlat) return;
    unawaited(_turnOverChores());
    notifyListeners();
  }

  // Shopping -----------------------------------------------------------------

  Future<void> addShopping(String name) {
    final id = newId();
    final item = ShoppingItem(
      id: id,
      name: name.trim(),
      addedBy: me,
      at: now,
    );
    return _try(() => _repo.commit([Put(Box.shopping, id, item.toJson())]));
  }

  Future<void> toggleBought(ShoppingItem item) => _try(
    () => _repo.commit([
      Put(
        Box.shopping,
        item.id,
        item.withBuyer(item.bought ? null : me).toJson(),
      ),
    ]),
  );

  Future<Undo> removeShopping(List<ShoppingItem> items) async {
    await _try(
      () =>
          _repo.commit([for (final i in items) Drop(Box.shopping, i.id)]),
    );
    return () => _try(
      () => _repo.commit([
        for (final i in items) Put(Box.shopping, i.id, i.toJson()),
      ]),
    );
  }

  // The door -----------------------------------------------------------------

  Future<void> place(List<Spot> spots) => _try(
    () => _repo.commit([for (final s in spots) Put(Box.door, s.id, s.toJson())]),
  );

  /// Puts every magnet back where the app would have put it.
  Future<void> tidyDoor() => _try(
    () => _repo.commit([for (final id in data.door.keys) Drop(Box.door, id)]),
  );

  // The flat -----------------------------------------------------------------

  Future<void> editFlat({String? name, String? enamel, Currency? currency}) =>
      _try(() async {
        if (name != null && name != flat.name) {
          await _repo.commit([
            for (final id in data.door.keys)
              if (id.startsWith('letter_')) Drop(Box.door, id),
          ]);
        }
        await _repo.saveFlat(
          flat.copyWith(name: name, enamel: enamel, currency: currency),
        );
      });

  Future<void> saveMate(Flatmate mate) => _try(
    () => _repo.saveFlat(
      flat.copyWith(
        everyone: [for (final m in flat.everyone) m.id == mate.id ? mate : m],
      ),
    ),
  );

  Future<void> addMate(String name, {String upi = ''}) {
    final effort = rota.effortByPerson(
      flat.mates.map((m) => m.id),
      data.effort.map((e) => e.entry),
      now: now,
      headStart: {for (final m in flat.mates) m.id: m.headStart},
    );
    final mate = Flatmate(
      id: newId(),
      name: name.trim(),
      tint: freeTint(flat.mates),
      upi: upi.trim(),
      headStart: effort.values.isEmpty ? 0 : effort.values.reduce(min),
    );
    return _try(
      () => _repo.saveFlat(flat.copyWith(everyone: [...flat.everyone, mate])),
    );
  }

  /// Only when nobody owes anybody on their account.
  bool canRemove(Flatmate mate) =>
      mate.id != me && (data.balances[mate.id] ?? 0) == 0;

  Future<void> removeMate(Flatmate mate) => _try(() async {
    final changes = <Change>[];
    for (final c in data.chores.where((c) => c.rota.contains(mate.id))) {
      final people = [for (final p in c.rota) if (p != mate.id) p];
      if (people.isEmpty) {
        changes.add(Drop(Box.chores, c.id));
        continue;
      }
      final turn = c.turn == mate.id
          ? comingTurns(choreId: c.id, people: people, points: c.points).first
          : c.turn;
      changes.add(
        Put(Box.chores, c.id, c.copyWith(rota: people, turn: turn).toJson()),
      );
    }
    await _repo.commit(changes);
    await _repo.saveFlat(
      flat.copyWith(
        everyone: [
          for (final m in flat.everyone)
            m.id == mate.id ? m.copyWith(gone: true) : m,
        ],
      ),
    );
  });

  Future<void> switchMe(String id) => _try(() => _repo.switchMe(id));

  @override
  void dispose() {
    _sub?.cancel();
    _home.dispose();
    super.dispose();
  }
}

/// First magnet colour nobody in [mates] is using.
int freeTint(Iterable<Flatmate> mates) {
  final used = {for (final m in mates) m.tint};
  for (var i = 0; i < maxFlatmates; i++) {
    if (!used.contains(i)) return i;
  }
  return mates.length % maxFlatmates;
}
