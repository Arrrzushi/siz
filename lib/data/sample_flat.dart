import '../engine/chore_rota.dart';
import '../engine/money.dart';
import '../engine/quick_add.dart' show Every;
import '../engine/repeats.dart';
import '../engine/split.dart';
import '../models/models.dart';
import 'device_box.dart';

const String sampleMe = 'aanya';

/// The print on the sample flat's door. It is drawn by the app: the flat is
/// made up, so there is no photograph of it.
List<(Photo, Spot)> samplePrints() => const [
  (
    Photo(
      id: 'sample-print',
      flat: 'sample',
      width: 900,
      height: 640,
      caption: 'Gokarna, all four of us',
      drawn: true,
    ),
    Spot(id: 'photo_sample-print', x: .70, y: .478, tilt: .045, z: 5),
  ),
];

/// A made-up flat for looking around. Every screen that shows it says so.
FlatData sampleFlat(DateTime now) {
  DateTime ago(int days, [int hour = 19]) {
    final d = addDays(dayOf(now), -days);
    final at = DateTime(d.year, d.month, d.day, hour, 12);
    if (at.isBefore(now)) return at;
    // Opened in the morning, today's bill cannot be from this evening.
    final early = now.subtract(const Duration(minutes: 10));
    return early.day == now.day ? early : now;
  }

  const people = ['aanya', 'kabir', 'meera', 'rohan'];
  final payments = <Payment>[];

  Bill bill(
    String id,
    String title,
    int rupees,
    String by,
    int days, {
    int paise = 0,
    SplitMode mode = SplitMode.equal,
    List<String> who = people,
    Map<String, int> values = const {},
    String note = '',
    List<String> paid = const [],
    DateTime? on,
    String? repeatOf,
  }) {
    final day = on ?? ago(days);
    final total = rupees * 100 + paise;
    final shares = splitBill(
      total: total,
      mode: mode,
      people: who,
      values: values,
      turn: turnFromId(id),
    );
    final cleared = <String, String>{};
    for (final p in paid) {
      final pid = 'pay_${id}_$p';
      payments.add(
        Payment(
          id: pid,
          from: p,
          to: by,
          amount: shares[p]!,
          at: on == null
              ? ago(days > 1 ? days - 1 : 0, 21)
              : day.add(const Duration(hours: 2)),
          billId: id,
        ),
      );
      cleared[p] = pid;
    }
    return Bill(
      id: id,
      title: title,
      amount: total,
      paidBy: by,
      on: day,
      mode: mode,
      values: values,
      shares: shares,
      cleared: cleared,
      note: note,
      repeatOf: repeatOf,
      createdAt: day,
    );
  }

  // Last month, finished and paid, so there is a whole month to look back on.
  final past = DateTime(now.year, now.month - 1);
  DateTime then(int day) => DateTime(past.year, past.month, day, 19, 12);
  List<String> but(String payer) => [for (final p in people) if (p != payer) p];
  const rentSplit = {'aanya': 3000, 'kabir': 2500, 'meera': 2500, 'rohan': 2000};

  final bills = [
    bill('s1', 'Blinkit', 1246, 'meera', 0, paise: 50, note: 'Kabir ate the chips'),
    bill('s2', 'Electricity', 3180, 'aanya', 2, paid: ['rohan'], repeatOf: 'r3'),
    bill(
      's3',
      'Biryani night',
      1890,
      'kabir',
      4,
      mode: SplitMode.shares,
      values: {'aanya': 1, 'kabir': 2, 'meera': 1, 'rohan': 2},
      note: 'Rohan had two',
    ),
    bill('s4', 'Wi-Fi', 1179, 'rohan', 6, paid: ['meera'], repeatOf: 'r4'),
    bill('s5', 'Water cans', 360, 'kabir', 8, paid: ['rohan']),
    bill('s6', 'Maid', 2400, 'meera', 10, paid: ['kabir', 'rohan'], repeatOf: 'r2'),
    bill('s7', 'Gas cylinder', 903, 'aanya', 13),
    for (final (id, title, rupees, by, day) in const [
      ('p1', 'Maid', 2400, 'meera', 2),
      ('p2', 'Blinkit', 874, 'kabir', 4),
      ('p3', 'Water cans', 360, 'kabir', 6),
      ('p4', 'Electricity', 2640, 'aanya', 9),
      ('p5', 'Pizza and the match', 1460, 'rohan', 11),
      ('p6', 'Wi-Fi', 1179, 'rohan', 12),
      ('p7', 'Blinkit', 1120, 'meera', 15),
      ('p8', 'Pest control', 1500, 'rohan', 18),
      ('p9', 'Momos', 520, 'aanya', 20),
      ('p10', 'Blinkit', 692, 'aanya', 23),
      ('p11', 'Fairy lights', 742, 'meera', 25),
      ('p12', 'Water cans', 360, 'kabir', 27),
    ])
      bill(id, title, rupees, by, 0, on: then(day), paid: but(by)),
    for (final (id, day) in [
      ('p0', then(1)),
      ('s8', DateTime(now.year, now.month, 1, now.day == 1 ? now.hour : 10)),
    ])
      bill(
        id,
        'Rent',
        48000,
        'aanya',
        0,
        on: day,
        mode: SplitMode.percent,
        values: rentSplit,
        paid: ['kabir', 'meera', 'rohan'],
        repeatOf: 'r1',
      ),
  ];

  Repeat repeat(
    String id,
    String title,
    int rupees,
    String by,
    int day, {
    bool ask = false,
    Map<String, int> values = const {},
  }) => Repeat(
    id: id,
    title: title,
    amount: rupees * 100,
    paidBy: by,
    people: people,
    mode: values.isEmpty ? SplitMode.equal : SplitMode.percent,
    values: values,
    every: Every.month,
    day: day,
    next: roundAfter(DateTime(now.year, now.month, day), Every.month, day: day, now: now),
    ask: ask,
  );

  Chore chore(
    String id,
    String name,
    String art,
    int points,
    int every,
    String turn,
    int dueIn, {
    bool done = false,
  }) => Chore(
    id: id,
    name: name,
    art: art,
    points: points,
    everyDays: every,
    rota: people,
    turn: turn,
    due: addDays(dayOf(now), dueIn),
    doneBy: done ? turn : null,
    doneAt: done ? now : null,
  );

  final chores = [
    chore('c1', 'Bins', 'bin', 1, 2, 'aanya', 0),
    chore('c2', 'Dishes', 'dishes', 2, 1, 'kabir', 0, done: true),
    chore('c3', 'Bathroom', 'bathroom', 4, 7, 'rohan', -1),
    chore('c4', 'Plants', 'plants', 1, 3, 'meera', 1),
  ];

  Effort effort(String chore, String by, int points, int days) => Effort(
    id: '${chore}_$days',
    choreId: chore,
    by: by,
    points: points,
    at: ago(days),
  );

  ShoppingItem item(String id, String name, String by, {String? bought}) =>
      ShoppingItem(
        id: id,
        name: name,
        addedBy: by,
        at: ago(1, 8).add(Duration(minutes: int.parse(id.substring(1)))),
        boughtBy: bought,
      );

  Spot at(String id, double x, double y, double tilt, int z) =>
      Spot(id: id, x: x, y: y, tilt: tilt, z: z);

  return FlatData(
    flat: const Flat(
      id: 'sample',
      name: 'Shanti',
      enamel: 'pistachio',
      currency: Currency.inr,
      sample: true,
      everyone: [
        Flatmate(id: 'aanya', name: 'Aanya', tint: 0, upi: 'aanya@example'),
        Flatmate(id: 'kabir', name: 'Kabir', tint: 1, upi: 'kabir@example'),
        Flatmate(id: 'meera', name: 'Meera', tint: 2, upi: 'meera@example'),
        Flatmate(id: 'rohan', name: 'Rohan', tint: 3),
      ],
    ),
    bills: bills,
    payments: payments,
    chores: chores,
    effort: [
      // Last month: Kabir on dishes, everybody on everything else.
      for (final (by, days) in const [
        ('kabir', [2, 3, 5, 7, 9, 11, 14, 16, 19, 22, 24, 26]),
        ('meera', [1, 4, 8, 13, 17, 21, 25]),
        ('rohan', [6, 12, 20, 27]),
        ('aanya', [5, 10, 15, 18, 23, 26]),
      ])
        for (final d in days)
          Effort(
            id: 'past_${by}_$d',
            choreId: d.isEven ? 'c2' : 'c1',
            by: by,
            points: d.isEven ? 2 : 1,
            at: then(d),
          ),
      for (final (n, by) in const ['meera', 'kabir', 'aanya', 'kabir'].indexed)
        Effort(id: 'past_bath_$n', choreId: 'c3', by: by, points: 4, at: then(6 + n * 7)),
      effort('c3', 'aanya', 4, 8),
      effort('c1', 'kabir', 1, 2),
      effort('c1', 'meera', 1, 4),
      effort('c2', 'rohan', 2, 1),
      effort('c2', 'meera', 2, 2),
      effort('c2', 'kabir', 2, 3),
      effort('c4', 'rohan', 1, 2),
      Effort(
        id: 'c2_${dayOf(now).toIso8601String().substring(0, 10)}',
        choreId: 'c2',
        by: 'kabir',
        points: 2,
        at: now,
      ),
    ],
    shopping: [
      item('i1', 'Milk', 'meera'),
      item('i2', 'Eggs', 'aanya', bought: 'aanya'),
      item('i3', 'Bread', 'kabir'),
      item('i4', 'Curd', 'meera', bought: 'aanya'),
      item('i5', 'Onions', 'rohan', bought: 'kabir'),
      item('i6', 'Tomatoes', 'rohan', bought: 'kabir'),
      item('i7', 'Coffee', 'aanya'),
      item('i8', 'Mustard oil', 'meera', bought: 'kabir'),
      item('i9', 'Dish soap', 'rohan'),
    ],
    repeats: [
      repeat('r1', 'Rent', 48000, 'aanya', 1, values: rentSplit),
      repeat('r2', 'Maid', 2400, 'meera', 2),
      repeat('r3', 'Electricity', 3180, 'aanya', 9, ask: true),
      repeat('r4', 'Wi-Fi', 1179, 'rohan', 12),
    ]..sort((a, b) => a.next.compareTo(b.next)),
    pins: [
      Pin(
        id: 'n1',
        kind: PinKind.note,
        by: 'meera',
        at: ago(1),
        text: 'Geyser guy comes Saturday at 11',
      ),
      for (final (id, art, by) in const [
        ('k1', 'boba', 'kabir'),
        ('k3', 'turn', 'kabir'),
      ])
        Pin(id: id, kind: PinKind.sticker, by: by, at: ago(20), art: art),
    ],
    door: {
      for (final s in [
        at('note', .25, .165, -.05, 2),
        at('bill_s1', .675, .15, .045, 3),
        at('month', .195, .365, -.03, 4),
        at('pin_n1', .475, .472, .04, 8),
        at('chore_c1', .165, .70, -.06, 11),
        at('chore_c2', .455, .715, .05, 12),
        at('chore_c3', .765, .735, -.03, 13),
        at('chore_c4', .775, .885, .05, 14),
        at('clip', .475, .872, .04, 10),
        at('pin_k1', .91, .19, .13, 15),
        at('pin_k3', .19, .872, -.09, 16),
      ])
        s.id: s,
    },
  );
}
