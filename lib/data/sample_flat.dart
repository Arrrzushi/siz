import '../engine/chore_rota.dart';
import '../engine/money.dart';
import '../engine/split.dart';
import '../models/models.dart';

const String sampleMe = 'aanya';

/// A made-up flat for looking around. Every screen that shows it says so.
FlatData sampleFlat(DateTime now) {
  DateTime ago(int days, [int hour = 19]) {
    final d = addDays(dayOf(now), -days);
    return DateTime(d.year, d.month, d.day, hour, 12);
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
  }) {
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
          at: ago(days > 1 ? days - 1 : 0, 21),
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
      on: ago(days),
      mode: mode,
      values: values,
      shares: shares,
      cleared: cleared,
      note: note,
      createdAt: ago(days),
    );
  }

  final bills = [
    bill('s1', 'Blinkit', 1246, 'meera', 0, paise: 50, note: 'Kabir ate the chips'),
    bill('s2', 'Electricity', 3180, 'aanya', 2, paid: ['rohan']),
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
    bill('s4', 'Wi-Fi', 1179, 'rohan', 6, paid: ['meera']),
    bill('s5', 'Water cans', 360, 'kabir', 8, paid: ['rohan']),
    bill('s6', 'Maid, December', 2400, 'meera', 10, paid: ['kabir', 'rohan']),
    bill('s7', 'Gas cylinder', 903, 'aanya', 13),
    bill('s8', 'Rent, December', 48000, 'aanya', 17,
        mode: SplitMode.percent,
        values: {'aanya': 3000, 'kabir': 2500, 'meera': 2500, 'rohan': 2000},
        paid: ['kabir', 'meera', 'rohan']),
    bill('s9', 'Pest control', 1500, 'rohan', 24, paid: ['aanya', 'kabir', 'meera']),
    bill('s10', 'Diwali lights', 742, 'meera', 39, paid: ['aanya', 'kabir', 'rohan']),
  ];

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
    door: {
      for (final s in [
        at('note', .25, .165, -.05, 2),
        at('bill_s1', .675, .15, .045, 3),
        at('bill_s3', .235, .40, .03, 5),
        at('bill_s2', .635, .455, -.05, 6),
        at('chore_c1', .17, .73, -.07, 11),
        at('chore_c2', .46, .75, .06, 12),
        at('chore_c3', .80, .735, -.03, 13),
        at('chore_c4', .74, .89, .05, 14),
        at('clip', .42, .878, .04, 10),
      ])
        s.id: s,
    },
  );
}
