import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'flat_repository.dart';

/// Keeps the whole flat as one JSON document on the device. No account, no
/// network. This is the default.
class LocalRepository implements FlatRepository {
  LocalRepository({this.slot = 'flat'});

  /// Lets the sample flat live beside a real one without touching it.
  final String slot;

  final _out = StreamController<FridgeState>.broadcast();
  FridgeState _state = const FridgeLoading();
  Json? _doc;
  Future<void>? _loading;
  Future<void> _writes = Future.value();

  String get _key => 'siz.$slot';

  @override
  bool get isShared => false;

  @override
  Stream<FridgeState> watch() async* {
    await (_loading ??= _load());
    yield _state;
    yield* _out.stream;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(_key);
    if (text == null) {
      _set(const FridgeEmpty());
      return;
    }
    try {
      _doc = jsonDecode(text) as Json;
      _set(_read());
    } catch (_) {
      _set(
        const FridgeFailed(
          'The flat saved on this device could not be read. '
          'You can start a new one; the old copy will be replaced.',
        ),
      );
    }
  }

  void _set(FridgeState s) {
    _state = s;
    if (!_out.isClosed) _out.add(s);
  }

  FridgeReady _read() {
    final doc = _doc!;
    return FridgeReady(
      flatDataFromBoxes(Json.from(doc['flat'] as Map), {
        for (final box in Box.values)
          box: [
            for (final j in (doc[box.name] as Map? ?? const {}).values)
              Json.from(j as Map),
          ],
      }),
      me: doc['me'] as String,
    );
  }

  Future<void> _save() {
    _set(_read());
    final text = jsonEncode(_doc);
    return _writes = _writes.catchError((_) {}).then((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(_key, text)) {
        throw const RepositoryException(
          'This device refused to save. Free some space and try again.',
        );
      }
    });
  }

  @override
  Future<void> create(FlatData data, {required String me}) {
    _doc = {
      'me': me,
      'flat': data.flat.toJson(),
      for (final e in boxesFromFlatData(data).entries) e.key.name: e.value,
    };
    return _save();
  }

  @override
  Future<void> saveFlat(Flat flat) {
    _doc!['flat'] = flat.toJson();
    return _save();
  }

  @override
  Future<void> commit(List<Change> changes) {
    for (final c in changes) {
      final box = (_doc![c.box.name] ??= <String, dynamic>{}) as Map;
      switch (c) {
        case Put():
          box[c.id] = c.json;
        case Drop():
          box.remove(c.id);
      }
    }
    return _save();
  }

  @override
  Future<void> switchMe(String memberId) {
    _doc!['me'] = memberId;
    return _save();
  }

  static const _notShared = RepositoryException(
    'This copy of SIZ keeps the flat on this device only, so there is no '
    'server to look codes up on.',
  );

  @override
  Future<String> createInvite(Flat flat) => Future.error(_notShared);

  @override
  Future<InviteLook> lookUpInvite(String code) => Future.error(_notShared);

  @override
  Future<void> join(InviteLook look, {String? seatId, required String name}) =>
      Future.error(_notShared);

  @override
  Future<void> leave() async {
    _doc = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    _set(const FridgeEmpty());
  }

  @override
  Future<void> dispose() => _out.close();
}

/// Shared by every repository: raw JSON per box to a sorted, typed snapshot.
FlatData flatDataFromBoxes(Json flat, Map<Box, List<Json>> boxes) {
  List<T> all<T>(Box box, T Function(Json) read) => [
    for (final j in boxes[box] ?? const <Json>[]) read(j),
  ];
  return FlatData(
    flat: Flat.fromJson(flat),
    bills: all(Box.bills, Bill.fromJson)
      ..sort((a, b) {
        final byDay = b.on.compareTo(a.on);
        return byDay != 0 ? byDay : b.createdAt.compareTo(a.createdAt);
      }),
    payments: all(Box.payments, Payment.fromJson)
      ..sort((a, b) => b.at.compareTo(a.at)),
    chores: all(Box.chores, Chore.fromJson)
      ..sort((a, b) {
        final byDue = a.due.compareTo(b.due);
        return byDue != 0 ? byDue : a.name.compareTo(b.name);
      }),
    effort: all(Box.effort, Effort.fromJson),
    shopping: all(Box.shopping, ShoppingItem.fromJson)
      ..sort((a, b) => a.at.compareTo(b.at)),
    repeats: all(Box.repeats, Repeat.fromJson)
      ..sort((a, b) => a.next.compareTo(b.next)),
    pins: all(Box.pins, Pin.fromJson)
      ..sort((a, b) => a.at.compareTo(b.at)),
    door: {for (final s in all(Box.door, Spot.fromJson)) s.id: s},
  );
}

Map<Box, Map<String, Json>> boxesFromFlatData(FlatData d) => {
  Box.bills: {for (final b in d.bills) b.id: b.toJson()},
  Box.payments: {for (final p in d.payments) p.id: p.toJson()},
  Box.chores: {for (final c in d.chores) c.id: c.toJson()},
  Box.effort: {for (final e in d.effort) e.id: e.toJson()},
  Box.shopping: {for (final s in d.shopping) s.id: s.toJson()},
  Box.repeats: {for (final r in d.repeats) r.id: r.toJson()},
  Box.pins: {for (final p in d.pins) p.id: p.toJson()},
  Box.door: {for (final s in d.door.values) s.id: s.toJson()},
};
