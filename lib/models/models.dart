import '../engine/chore_rota.dart';
import '../engine/money.dart';
import '../engine/settle_up.dart';
import '../engine/split.dart';

typedef Json = Map<String, dynamic>;

/// The most people one fridge can hold.
const int maxFlatmates = 8;

DateTime _date(Object? v) => DateTime.parse(v! as String);
DateTime? _dateOrNull(Object? v) => v == null ? null : _date(v);
Map<String, int> _ints(Object? v) => {
  for (final e in (v as Map? ?? const {}).entries)
    e.key as String: (e.value as num).toInt(),
};

class Flatmate {
  const Flatmate({
    required this.id,
    required this.name,
    required this.tint,
    this.upi = '',
    this.uid,
    this.headStart = 0,
    this.gone = false,
  });

  final String id;
  final String name;

  /// Index into the magnet plastics. It is this person's magnet everywhere.
  final int tint;
  final String upi;

  /// The signed-in account on this seat, when the flat is shared.
  final String? uid;

  /// Effort points given on joining so a newcomer starts level.
  final int headStart;

  /// Moved out. Kept so old bills still read properly.
  final bool gone;

  String get initial =>
      name.trim().isEmpty ? '?' : String.fromCharCode(name.trim().runes.first).toUpperCase();

  Flatmate copyWith({
    String? name,
    int? tint,
    String? upi,
    String? uid,
    bool? gone,
  }) => Flatmate(
    id: id,
    name: name ?? this.name,
    tint: tint ?? this.tint,
    upi: upi ?? this.upi,
    uid: uid ?? this.uid,
    headStart: headStart,
    gone: gone ?? this.gone,
  );

  Json toJson() => {
    'id': id,
    'name': name,
    'tint': tint,
    'upi': upi,
    'uid': uid,
    'headStart': headStart,
    'gone': gone,
  };

  factory Flatmate.fromJson(Json j) => Flatmate(
    id: j['id'] as String,
    name: j['name'] as String,
    tint: (j['tint'] as num).toInt(),
    upi: j['upi'] as String? ?? '',
    uid: j['uid'] as String?,
    headStart: (j['headStart'] as num?)?.toInt() ?? 0,
    gone: j['gone'] as bool? ?? false,
  );
}

class Flat {
  const Flat({
    required this.id,
    required this.name,
    required this.enamel,
    required this.currency,
    required this.everyone,
    this.sample = false,
  });

  final String id;
  final String name;

  /// Name of an entry in `Enamel`.
  final String enamel;
  final Currency currency;

  /// Includes people who have moved out. See [mates].
  final List<Flatmate> everyone;
  final bool sample;

  List<Flatmate> get mates => [
    for (final m in everyone)
      if (!m.gone) m,
  ];

  Flatmate mate(String id) => everyone.firstWhere(
    (m) => m.id == id,
    orElse: () => Flatmate(id: id, name: 'Someone', tint: 0, gone: true),
  );

  Flat copyWith({
    String? name,
    String? enamel,
    Currency? currency,
    List<Flatmate>? everyone,
  }) => Flat(
    id: id,
    name: name ?? this.name,
    enamel: enamel ?? this.enamel,
    currency: currency ?? this.currency,
    everyone: everyone ?? this.everyone,
    sample: sample,
  );

  Json toJson() => {
    'id': id,
    'name': name,
    'enamel': enamel,
    'currency': currency.code,
    'sample': sample,
    'members': {for (final m in everyone) m.id: m.toJson()},
    'order': [for (final m in everyone) m.id],
  };

  factory Flat.fromJson(Json j) {
    final members = {
      for (final e in (j['members'] as Map).entries)
        e.key as String: Flatmate.fromJson(Json.from(e.value as Map)),
    };
    final order = [
      for (final id in (j['order'] as List? ?? const []))
        if (members.containsKey(id)) id as String,
    ];
    for (final id in members.keys) {
      if (!order.contains(id)) order.add(id);
    }
    return Flat(
      id: j['id'] as String,
      name: j['name'] as String,
      enamel: j['enamel'] as String? ?? 'pistachio',
      currency: Currency.fromCode(j['currency'] as String?),
      sample: j['sample'] as bool? ?? false,
      everyone: [for (final id in order) members[id]!],
    );
  }
}

class Bill {
  const Bill({
    required this.id,
    required this.title,
    required this.amount,
    required this.paidBy,
    required this.on,
    required this.mode,
    required this.shares,
    required this.createdAt,
    this.values = const {},
    this.cleared = const {},
    this.note = '',
  });

  final String id;
  final String title;
  final int amount;
  final String paidBy;
  final DateTime on;
  final SplitMode mode;

  /// What was typed for the split, kept so the bill can be edited.
  final Map<String, int> values;

  /// What each person owes of this bill. Always adds up to [amount].
  final Map<String, int> shares;

  /// Person to the payment that cleared their share.
  final Map<String, String> cleared;
  final String note;
  final DateTime createdAt;

  bool isCleared(String id) =>
      id == paidBy || (shares[id] ?? 0) == 0 || cleared.containsKey(id);

  /// Shares that still have to reach the payer.
  Map<String, int> get open => {
    for (final e in shares.entries)
      if (!isCleared(e.key)) e.key: e.value,
  };

  int get openTotal => open.values.fold(0, (a, b) => a + b);
  bool get isSettled => open.isEmpty;

  Bill copyWith({Map<String, String>? cleared}) => Bill(
    id: id,
    title: title,
    amount: amount,
    paidBy: paidBy,
    on: on,
    mode: mode,
    values: values,
    shares: shares,
    cleared: cleared ?? this.cleared,
    note: note,
    createdAt: createdAt,
  );

  Json toJson() => {
    'id': id,
    'title': title,
    'amount': amount,
    'paidBy': paidBy,
    'on': on.toIso8601String(),
    'mode': mode.name,
    'values': values,
    'shares': shares,
    'cleared': cleared,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Bill.fromJson(Json j) => Bill(
    id: j['id'] as String,
    title: j['title'] as String,
    amount: (j['amount'] as num).toInt(),
    paidBy: j['paidBy'] as String,
    on: _date(j['on']),
    mode: SplitMode.fromName(j['mode'] as String?),
    values: _ints(j['values']),
    shares: _ints(j['shares']),
    cleared: Map<String, String>.from(j['cleared'] as Map? ?? const {}),
    note: j['note'] as String? ?? '',
    createdAt: _date(j['createdAt']),
  );
}

class Payment {
  const Payment({
    required this.id,
    required this.from,
    required this.to,
    required this.amount,
    required this.at,
    this.billId,
  });

  final String id;
  final String from;
  final String to;
  final int amount;
  final DateTime at;

  /// Set when this paid one person's share of one bill.
  final String? billId;

  Json toJson() => {
    'id': id,
    'from': from,
    'to': to,
    'amount': amount,
    'at': at.toIso8601String(),
    'billId': billId,
  };

  factory Payment.fromJson(Json j) => Payment(
    id: j['id'] as String,
    from: j['from'] as String,
    to: j['to'] as String,
    amount: (j['amount'] as num).toInt(),
    at: _date(j['at']),
    billId: j['billId'] as String?,
  );
}

class Chore {
  const Chore({
    required this.id,
    required this.name,
    required this.art,
    required this.points,
    required this.everyDays,
    required this.rota,
    required this.turn,
    required this.due,
    this.doneBy,
    this.doneAt,
  });

  final String id;
  final String name;

  /// Key into the chore drawings.
  final String art;

  /// 1 (a minute) to 5 (an afternoon).
  final int points;
  final int everyDays;
  final List<String> rota;

  /// Whose turn it is now.
  final String turn;
  final DateTime due;
  final String? doneBy;
  final DateTime? doneAt;

  bool get isDone => doneAt != null;

  Chore copyWith({
    String? name,
    String? art,
    int? points,
    int? everyDays,
    List<String>? rota,
    String? turn,
    DateTime? due,
    String? doneBy,
    DateTime? doneAt,
    bool clearDone = false,
  }) => Chore(
    id: id,
    name: name ?? this.name,
    art: art ?? this.art,
    points: points ?? this.points,
    everyDays: everyDays ?? this.everyDays,
    rota: rota ?? this.rota,
    turn: turn ?? this.turn,
    due: due ?? this.due,
    doneBy: clearDone ? null : doneBy ?? this.doneBy,
    doneAt: clearDone ? null : doneAt ?? this.doneAt,
  );

  Json toJson() => {
    'id': id,
    'name': name,
    'art': art,
    'points': points,
    'everyDays': everyDays,
    'rota': rota,
    'turn': turn,
    'due': due.toIso8601String(),
    'doneBy': doneBy,
    'doneAt': doneAt?.toIso8601String(),
  };

  factory Chore.fromJson(Json j) => Chore(
    id: j['id'] as String,
    name: j['name'] as String,
    art: j['art'] as String? ?? 'broom',
    points: (j['points'] as num).toInt(),
    everyDays: (j['everyDays'] as num).toInt(),
    rota: List<String>.from(j['rota'] as List),
    turn: j['turn'] as String,
    due: _date(j['due']),
    doneBy: j['doneBy'] as String?,
    doneAt: _dateOrNull(j['doneAt']),
  );
}

/// One finished chore, kept for the fairness sum.
class Effort {
  const Effort({
    required this.id,
    required this.choreId,
    required this.by,
    required this.points,
    required this.at,
  });
  final String id;
  final String choreId;
  final String by;
  final int points;
  final DateTime at;

  EffortEntry get entry =>
      EffortEntry(choreId: choreId, by: by, points: points, at: at);

  Json toJson() => {
    'id': id,
    'choreId': choreId,
    'by': by,
    'points': points,
    'at': at.toIso8601String(),
  };

  factory Effort.fromJson(Json j) => Effort(
    id: j['id'] as String,
    choreId: j['choreId'] as String,
    by: j['by'] as String,
    points: (j['points'] as num).toInt(),
    at: _date(j['at']),
  );
}

class ShoppingItem {
  const ShoppingItem({
    required this.id,
    required this.name,
    required this.addedBy,
    required this.at,
    this.boughtBy,
  });
  final String id;
  final String name;
  final String addedBy;
  final DateTime at;
  final String? boughtBy;

  bool get bought => boughtBy != null;

  ShoppingItem withBuyer(String? who) =>
      ShoppingItem(id: id, name: name, addedBy: addedBy, at: at, boughtBy: who);

  Json toJson() => {
    'id': id,
    'name': name,
    'addedBy': addedBy,
    'at': at.toIso8601String(),
    'boughtBy': boughtBy,
  };

  factory ShoppingItem.fromJson(Json j) => ShoppingItem(
    id: j['id'] as String,
    name: j['name'] as String,
    addedBy: j['addedBy'] as String,
    at: _date(j['at']),
    boughtBy: j['boughtBy'] as String?,
  );
}

/// Where something sits on the door. Fractions of the door, so the same
/// arrangement works on a small phone and a tablet.
class Spot {
  const Spot({
    required this.id,
    required this.x,
    required this.y,
    required this.tilt,
    required this.z,
  });

  /// `bill_<id>`, `chore_<id>`, `letter_<n>`, `note` or `clip`.
  final String id;
  final double x;
  final double y;
  final double tilt;

  /// Paint order. Whatever was touched last is on top.
  final int z;

  Json toJson() => {'id': id, 'x': x, 'y': y, 'tilt': tilt, 'z': z};

  factory Spot.fromJson(Json j) => Spot(
    id: j['id'] as String,
    x: (j['x'] as num).toDouble(),
    y: (j['y'] as num).toDouble(),
    tilt: (j['tilt'] as num).toDouble(),
    z: (j['z'] as num).toInt(),
  );
}

/// Everything on one fridge at one moment. Immutable.
class FlatData {
  FlatData({
    required this.flat,
    this.bills = const [],
    this.payments = const [],
    this.chores = const [],
    this.effort = const [],
    this.shopping = const [],
    this.door = const {},
  });

  final Flat flat;

  /// Newest first.
  final List<Bill> bills;
  final List<Payment> payments;
  final List<Chore> chores;
  final List<Effort> effort;
  final List<ShoppingItem> shopping;
  final Map<String, Spot> door;

  /// Positive: the flat owes them. Negative: they owe the flat.
  late final Map<String, int> balances = () {
    final b = {for (final m in flat.everyone) m.id: 0};
    for (final bill in bills) {
      b[bill.paidBy] = (b[bill.paidBy] ?? 0) + bill.amount;
      for (final s in bill.shares.entries) {
        b[s.key] = (b[s.key] ?? 0) - s.value;
      }
    }
    for (final p in payments) {
      b[p.from] = (b[p.from] ?? 0) + p.amount;
      b[p.to] = (b[p.to] ?? 0) - p.amount;
    }
    return b;
  }();

  late final List<Transfer> plan = settleUp(balances);

  /// How many payments it would take if every bill were paid back one by one.
  late final int openShares = bills.fold(0, (n, b) => n + b.open.length);
}
