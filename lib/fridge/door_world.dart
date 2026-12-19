import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../data/device_box.dart';
import '../engine/chore_rota.dart';
import '../engine/money.dart';
import '../engine/settle_up.dart';
import '../models/models.dart';
import '../theme/look.dart';
import '../theme/words.dart';
import 'art/chore_art.dart';
import 'art/sticker_art.dart';
import 'door_paint.dart';
import 'hanging.dart';
import 'magnets.dart';
import 'paper.dart';
import 'pinned.dart';
import 'receipt.dart';

enum DoorKind {
  letter, note, month, bill, slip, clip, sticky, photo, chore, sticker, loose, tag,
}

/// What is on the door besides the flat's own bills and chores.
class DoorExtras {
  const DoorExtras({
    this.prints = const [],
    this.slips = const [],
    this.month,
    this.develop,
  });
  final List<Photo> prints;
  final List<Repeat> slips;

  /// A finished month nobody here has read yet: its name and what it came to.
  final (String name, String total)? month;

  /// The picture for a print, once it is ready.
  final ui.Image? Function(Photo)? develop;
}

/// One thing on the door: its body in the physics, its pictures, and what it
/// stands for.
class DoorItem {
  DoorItem(this.id, this.kind, this.body, this.size, this.pin);

  final String id;
  final DoorKind kind;
  final Hanging body;

  /// Unscaled size, and where the magnet is inside it.
  Size size;
  Offset pin;
  int z = 0;

  /// 0 shows the front, 1 the back.
  final Spring flip = Spring(0, stiffness: 150, damping: 15);

  /// For letters: the first of a word, so the name can wrap between words.
  bool startsWord = false;

  String _key = '';
  Baked? front;
  Baked? back;
  Baked? shadow;
  Plastic plastic = plastics.first;
  String initial = '';
  double curl = .5;
  String label = '';
  String action = '';
  Bill? bill;
  Chore? chore;
  Pin? sticky;
  Photo? photo;
  Repeat? slip;

  /// Whether someone has put it here on purpose.
  bool placed = false;

  void _drop() {
    front?.dispose();
    back?.dispose();
    shadow?.dispose();
    front = back = shadow = null;
  }
}

/// Everything on the door, and the physics that moves it.
class DoorWorld extends ChangeNotifier {
  DoorWorld({this.onClack, this.random});

  /// Called each time a magnet snaps onto the steel.
  final VoidCallback? onClack;
  final math.Random? random;

  final Map<String, DoorItem> _items = {};
  Size size = Size.zero;
  double _scale = 2;

  /// Everything on the door grows with the door and with the text size.
  double zoom = 1;
  bool still = false;
  String? focused;

  /// Bills that are open but did not fit.
  int clipped = 0;

  /// Items newly created by [sync] drop onto the door from above.
  bool dropNew = false;

  /// How much of the door, from the top, new things may land on. The rest is
  /// behind the magnet tin while the door is being dressed.
  double landing = 1;

  /// Things put down by hand from the magnet tin. They land where they were
  /// let go, not from above.
  final Set<String> carried = {};

  /// Only the flat's name, for the set-up screen.
  bool lettersOnly = false;
  String _letterLine = '';

  List<DoorItem> get painted =>
      _items.values.toList()..sort((a, b) => a.z.compareTo(b.z));

  /// Reading order for keyboards and screen readers.
  List<DoorItem> get ordered => _items.values.toList()
    ..sort((a, b) {
      final k = a.kind.index.compareTo(b.kind.index);
      if (k != 0) return k;
      final y = (a.body.target.dy / 80).round().compareTo((b.body.target.dy / 80).round());
      return y != 0 ? y : a.body.target.dx.compareTo(b.body.target.dx);
    });

  DoorItem? operator [](String? id) => _items[id];

  int get topZ => _items.values.fold(
    0,
    (m, i) => i.kind == DoorKind.tag ? m : math.max(m, i.z),
  );

  // Layout -------------------------------------------------------------------

  /// Returns true when the door changed size and everything was re-placed.
  bool resize(Size next, double pixelRatio, double textScale) {
    final nextZoom =
        math.min(next.width / 378, next.height / 700).clamp(.9, 1.34) * textScale.clamp(1.0, 1.08);
    final nextScale = (pixelRatio * nextZoom).clamp(1.5, 3.6);
    if (next == size && nextZoom == zoom && nextScale == _scale) return false;
    if (nextScale != _scale || nextZoom != zoom) {
      for (final i in _items.values) {
        i._drop();
        i._key = '';
      }
    }
    final old = size;
    size = next;
    zoom = nextZoom;
    _scale = nextScale;
    if (!old.isEmpty) {
      for (final i in _items.values) {
        if (i.kind == DoorKind.tag) {
          _hangTag(i);
          continue;
        }
        final p = i.body.target;
        i.body.target = keepOnDoor(
          i,
          Offset(p.dx / old.width * next.width, p.dy / old.height * next.height),
        );
        i.body.pin = i.body.target;
      }
    }
    return true;
  }

  Rect restRect(DoorItem i, [Offset? at]) {
    final p = at ?? i.body.target;
    return (p - i.pin * zoom) & (i.size * zoom);
  }

  Offset keepOnDoor(DoorItem i, Offset p) {
    const edge = 7.0;
    final s = i.size * zoom, pin = i.pin * zoom;
    final y = p.dy.clamp(
      edge + pin.dy,
      math.max(edge + pin.dy, size.height - edge - (s.height - pin.dy)),
    );
    final handle = handleRect(size).inflate(6);
    final rect = restRect(i, Offset(p.dx, y.toDouble()));
    final right = rect.bottom > handle.top && rect.top < handle.bottom
        ? handle.left
        : size.width - edge;
    return Offset(
      p.dx
          .clamp(edge + pin.dx, math.max(edge + pin.dx, right - (s.width - pin.dx)))
          .toDouble(),
      y.toDouble(),
    );
  }

  /// How many bills fit, after everything else that wants the room.
  int _capacity({required int chores, required int papers}) {
    final area = size.width * size.height / (zoom * zoom);
    final least = papers == 0 ? 3 : papers < 3 ? 2 : 1;
    return ((area - 120000 - papers * 28000) / 65000).floor().clamp(least, 9) -
        (papers == 0 && chores > 4 ? 1 : 0);
  }

  /// Brings the door in line with the flat. Bodies keep their motion; only
  /// pictures whose words changed are drawn again.
  void sync(
    FlatData data, {
    required String me,
    required DateTime now,
    DoorExtras extras = const DoorExtras(),
    Map<String, Spot>? spots,
  }) {
    if (size.isEmpty) return;
    final flat = data.flat;
    final keep = <String>{};
    final fresh = <DoorItem>[];

    DoorItem put(
      String id,
      DoorKind kind, {
      required Size size,
      required Offset pin,
      required double arm,
      double stiffness = 0,
      double grip = 560,
    }) {
      keep.add(id);
      var item = _items[id];
      if (item == null) {
        item = DoorItem(
          id,
          kind,
          Hanging(
            pin: Offset.zero,
            arm: arm * zoom,
            stiffness: stiffness,
            grip: grip,
          ),
          size,
          pin,
        );
        _items[id] = item;
        item.z = topZ + 1;
        fresh.add(item);
      } else {
        item
          ..size = size
          ..pin = pin;
      }
      return item;
    }

    bool changed(DoorItem i, String key) {
      if (i._key == key && i.front != null) return false;
      i
        .._drop()
        .._key = key;
      return true;
    }

    // Letters.
    final colours = _letterColours(Enamel.of(flat.enamel));
    final letters = <String>[];
    final starts = <bool>[];
    var gap = true;
    for (final c in flat.name.characters) {
      if (c.trim().isEmpty) {
        gap = true;
      } else if (letters.length < 14) {
        letters.add(c);
        starts.add(gap);
        gap = false;
      }
    }
    final fontSize = letters.length <= 7 ? 60.0 : 46.0;
    for (final (n, ch) in letters.indexed) {
      final plastic = colours[n % colours.length];
      final magnet = LetterMagnet(ch.toUpperCase(), plastic, fontSize);
      final item = put(
        'letter_$n',
        DoorKind.letter,
        size: magnet.size,
        pin: Offset(magnet.size.width / 2, magnet.size.height * .42),
        arm: 30,
        stiffness: 240,
        grip: 820,
      )..startsWord = starts[n];
      if (changed(item, '$ch${plastic.face}$fontSize')) {
        item
          ..front = magnet.bake(_scale)
          ..shadow = bakeShadow(item.front!, _scale)
          ..label = 'Letter magnet $ch'
          ..action = '';
      }
    }

    if (lettersOnly) {
      _finishSync(keep, fresh, spots ?? data.door);
      return;
    }

    // The running total.
    final note = _noteWords(data, me);
    final noteItem = put(
      'note',
      DoorKind.note,
      size: noteSize,
      pin: notePin,
      arm: 62,
      grip: 500,
    )..curl = .42;
    if (changed(noteItem, note.join('|'))) {
      noteItem
        ..front = bakeNote(
          headline: note[0],
          amount: note[1],
          lines: note.sublist(2),
          scale: _scale,
        )
        ..label = '${note[0]} ${note[1]}. ${note.skip(2).join(' ')}'
        ..action = 'Open settle up';
    }

    // Bills: what this person can act on first, then the last to be put up.
    // Not by the date on the bill: one that was just printed has to be there.
    final open = data.bills.where((b) => !b.isSettled).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    bool mine(Bill b) => b.paidBy == me || b.open.containsKey(me);
    final ranked = [...open.where(mine), ...open.where((b) => !mine(b))];
    final paidAt = {for (final p in data.payments) p.id: p.at};
    final justPaid = data.bills.where((b) {
      if (!b.isSettled || b.cleared.isEmpty) return false;
      return b.cleared.values.any((id) {
        final at = paidAt[id];
        return at != null && now.difference(at).inHours < 24;
      });
    });
    final room = _capacity(
      chores: data.chores.length,
      papers: extras.prints.length +
          extras.slips.length +
          (extras.month == null ? 0 : 1) +
          data.pins.where((p) => p.kind == PinKind.note).length,
    );
    final shown = [...ranked, ...justPaid].take(room).toList();
    clipped = math.max(0, ranked.length - room);
    for (final bill in shown) {
      final text = ReceiptText.of(bill, flat, me: me, now: now);
      final sheet = ReceiptSheet(text, width: 138, large: false);
      final payer = flat.mate(bill.paidBy);
      final item = put(
        'bill_${bill.id}',
        DoorKind.bill,
        size: Size(sheet.width, sheet.height),
        pin: sheet.pin,
        arm: sheet.height * .48,
        grip: 520,
      )..bill = bill;
      if (changed(item, '${text.key}${payer.tint}${payer.name}')) {
        final seed = _seed(item.id);
        item
          ..front = sheet.bake(_scale)
          ..plastic = plasticOf(payer.tint)
          ..initial = payer.initial
          ..curl = .55 + seed * .45
          ..label =
              '${bill.title}, ${formatMoney(bill.amount, flat.currency)}, '
              '${text.payer.toLowerCase()}, ${text.date}. '
              '${text.hasStub
                  ? '${text.stubLabel} ${text.stubAmount}.'
                  : text.paid
                  ? 'Paid.'
                  : 'Your share is paid.'}'
          ..action = 'Open the receipt';
      }
    }

    if (extras.month case (final name, final total)) {
      final item = put(
        'month',
        DoorKind.month,
        size: rollSize,
        pin: rollPin,
        arm: 62,
        grip: 500,
      );
      if (changed(item, '$name$total')) {
        item
          ..front = bakeRoll(month: name, total: total, scale: _scale)
          ..curl = 1
          ..label = '$name is over. The flat spent $total'
          ..action = 'Print the month';
      }
    }
    for (final r in extras.slips.take(3)) {
      final item = put(
        'slip_${r.id}',
        DoorKind.slip,
        size: slipSize,
        pin: slipPin,
        arm: 54,
        grip: 520,
      )..slip = r;
      final payer = flat.mate(r.paidBy);
      final when = tillDate(r.next);
      if (changed(item, '${r.title}$when${payer.tint}${payer.name}')) {
        item
          ..front = bakeSlip(title: r.title, when: when, scale: _scale)
          ..plastic = plasticOf(payer.tint)
          ..initial = payer.initial
          ..label = '${r.title} has come round again and needs its amount'
          ..action = 'Fill it in';
      }
    }

    // What people put up because they wanted to.
    for (final p in data.pins) {
      final by = flat.mate(p.by);
      switch (p.kind) {
        case PinKind.note:
          final to = p.to == null ? null : (p.to == me ? 'You' : flat.mate(p.to!).name);
          final item = put(
            'pin_${p.id}',
            DoorKind.sticky,
            size: stickySize,
            pin: stickyPin,
            arm: 44,
            stiffness: 300,
            grip: 640,
          )..sticky = p;
          if (changed(item, '${p.text}|$to|${by.name}|${p.tint}')) {
            item
              ..front = bakeSticky(
                text: p.text,
                to: to,
                from: by.name,
                paperTint: p.tint,
                scale: _scale,
              )
              ..curl = .6 + _seed(p.id) * .35
              ..label = 'Note from ${by.name}${to == null ? '' : ' to $to'}: ${p.text}'
              ..action = 'Open the note';
          }
        case PinKind.sticker:
          final sticker = Sticker.of(p.art);
          final item = put(
            'pin_${p.id}',
            DoorKind.sticker,
            size: sticker.size,
            pin: Offset(sticker.size.width / 2, sticker.size.height * .45),
            arm: 30,
            stiffness: 420,
            grip: 900,
          )..sticky = p;
          if (changed(item, p.art)) {
            item
              ..front = sticker.bake(_scale)
              ..shadow = bakeShadow(item.front!, _scale)
              ..label = '${sticker.label} sticker'
              ..action = 'Peel it off';
          }
        case PinKind.letter:
          final plastic = plasticOf(p.tint);
          final magnet = LetterMagnet(p.text.toUpperCase(), plastic, 40);
          final item = put(
            'pin_${p.id}',
            DoorKind.loose,
            size: magnet.size,
            pin: Offset(magnet.size.width / 2, magnet.size.height * .42),
            arm: 30,
            stiffness: 240,
            grip: 820,
          )..sticky = p;
          if (changed(item, '${p.text}${p.tint}')) {
            item
              ..front = magnet.bake(_scale)
              ..shadow = bakeShadow(item.front!, _scale)
              ..label = 'Letter magnet ${p.text}'
              ..action = 'Take it off';
          }
      }
    }
    for (final p in extras.prints) {
      final size = printSize(p.width, p.height);
      final image = extras.develop?.call(p);
      final item = put(
        'photo_${p.id}',
        DoorKind.photo,
        size: size,
        pin: Offset(size.width / 2, 12),
        arm: size.height * .46,
        stiffness: 12,
        grip: 520,
      )..photo = p;
      if (changed(item, '${p.caption}|${image != null}')) {
        item
          ..front = bakePrint(image, size: size, caption: p.caption, scale: _scale)
          ..plastic = plastics[(_seed(p.id) * plastics.length).floor()]
          ..curl = .22
          ..label = p.caption.isEmpty ? 'A photo' : 'A photo, ${p.caption}'
          ..action = 'Look at it';
      }
    }

    if (clipped > 0) {
      final item = put(
        'clip',
        DoorKind.clip,
        size: clipSize,
        pin: clipPin,
        arm: 46,
        stiffness: 26,
        grip: 360,
      );
      if (changed(item, '$clipped')) {
        item
          ..front = bakeClip(count: clipped, scale: _scale)
          ..shadow = bakeShadow(item.front!, _scale)
          ..label = '${plural(clipped, 'more bill')} under the clip'
          ..action = 'Open the list';
      }
    }

    // Chores.
    for (final chore in data.chores.take(8)) {
      final who = flat.mate(chore.isDone ? chore.doneBy! : chore.turn);
      final name = who.id == me ? 'You' : who.name;
      final when = dueWords(chore.due, now);
      final late = daysBetween(now, chore.due) < 0;
      final item = put(
        'chore_${chore.id}',
        DoorKind.chore,
        size: choreSize,
        pin: const Offset(54, 30),
        arm: 34,
        stiffness: 190,
        grip: 720,
      );
      if (item.chore?.isDone != chore.isDone && item.chore != null) {
        item.flip.target = chore.isDone ? 1 : 0;
        if (still) item.flip.jump(item.flip.target);
      } else if (item.chore == null) {
        item.flip.jump(chore.isDone ? 1 : 0);
      }
      item.chore = chore;
      final key = '${chore.name}${chore.art}$name$when$late${who.tint}';
      if (item._key != key || item.front == null) {
        // While it is turning over, the side going out of view keeps its old
        // words, so only redraw what can be seen changing.
        final kind = choreKind(chore.art);
        Baked side(bool done) => bakeChore(
          kind.art,
          name: chore.name,
          who: name,
          when: when,
          late: late,
          plastic: plasticOf(who.tint),
          initial: who.initial,
          done: done,
          scale: _scale,
        );
        item
          .._drop()
          .._key = key
          ..front = side(false)
          ..back = side(true)
          ..shadow = bakeShadow(item.front!, _scale);
      }
      item
        ..label = chore.isDone
            ? '${chore.name}, done by $name'
            : '${chore.name}, $name, $when'
        ..action = chore.isDone ? 'Flip back to not done' : 'Flip to done';
    }

    // The tag on the handle cannot be moved, only pulled.
    final toBuy = data.shopping.where((i) => !i.bought).length;
    final tag = put(
      'tag',
      DoorKind.tag,
      size: tagSize,
      pin: tagPin,
      arm: 44,
    );
    if (changed(tag, '$toBuy')) {
      tag
        ..front = bakeTag(toBuy: toBuy, scale: _scale)
        ..shadow = bakeShadow(tag.front!, _scale)
        ..label = toBuy == 0
            ? 'Shopping list, all bought'
            : 'Shopping list, $toBuy to buy'
        ..action = 'Open the fridge';
    }
    _hangTag(tag);
    _finishSync(keep, fresh, spots ?? data.door);
  }

  void _finishSync(Set<String> keep, List<DoorItem> fresh, Map<String, Spot> door) {
    for (final id in _items.keys.toList()) {
      if (!keep.contains(id)) _items.remove(id)!._drop();
    }
    _arrange(fresh, door);
    notifyListeners();
  }

  void _hangTag(DoorItem tag) {
    final h = handleRect(size);
    tag.body
      ..target = Offset(h.center.dx, h.bottom - 32)
      ..pin = Offset(h.center.dx, h.bottom - 32)
      ..rest = .05;
    tag.z = 1 << 20;
  }

  List<String> _noteWords(FlatData data, String me) {
    final c = data.flat.currency;
    final net = data.balances[me] ?? 0;
    String name(String id) => data.flat.mate(id).name;
    if (net < 0) {
      final pay = data.plan.where((Transfer t) => t.from == me).toList();
      return [
        'You owe',
        formatMoney(-net, c),
        'to ${listNames([for (final t in pay) name(t.to)], show: 2)}',
      ];
    }
    if (net > 0) {
      final get = data.plan.where((Transfer t) => t.to == me).toList();
      return [
        'You get back',
        formatMoney(net, c),
        'from ${listNames([for (final t in get) name(t.from)], show: 2)}',
      ];
    }
    return [
      'You are',
      'all square',
      data.bills.isEmpty ? 'no bills yet' : 'nothing to pay',
    ];
  }

  double _seed(String id) {
    var h = 17;
    for (final u in id.codeUnits) {
      h = (h * 31 + u) & 0xffffff;
    }
    return (h % 1000) / 1000;
  }

  List<Plastic> _letterColours(Enamel e) => [
    for (final i in switch (e) {
      Enamel.tomato => const [2, 1, 3, 4],
      Enamel.butter => const [0, 1, 3, 6],
      Enamel.powder => const [0, 2, 3, 1],
      Enamel.pink => const [1, 2, 3, 0],
      Enamel.pistachio => const [0, 1, 2, 5],
      Enamel.tangerine => const [1, 5, 2, 3],
      Enamel.midnight => const [2, 0, 3, 4],
      Enamel.steel => const [0, 1, 2, 3],
    })
      plastics[i],
  ];

  void _arrange(List<DoorItem> fresh, Map<String, Spot> saved) {
    // Anything someone else moved glides to its new place.
    for (final i in _items.values) {
      final s = saved[i.id];
      if (s == null || i.body.held) continue;
      final p = keepOnDoor(i, Offset(s.x * size.width, s.y * size.height));
      i
        ..placed = true
        ..z = s.z;
      if (!fresh.contains(i) && (p - i.body.target).distance > 1) {
        i.body
          ..target = p
          ..rest = s.tilt;
        if (still) i.body.settle();
      } else if (fresh.contains(i)) {
        i.body.target = p;
        i.body.rest = s.tilt;
      }
    }
    final letters = [
      for (final i in _items.values)
        if (i.kind == DoorKind.letter && !i.placed) i,
    ];
    final line = '$size${letters.map((l) => '${l._key}${l.startsWord}').join()}';
    if (line != _letterLine) {
      _letterLine = line;
      _layLetters(letters);
      if (still) {
        for (final l in letters) {
          l.body.settle();
        }
      }
    }
    final settled = [
      for (final i in _items.values)
        if (!fresh.contains(i) ||
            i.placed ||
            i.kind == DoorKind.letter ||
            i.kind == DoorKind.tag)
          i,
    ];
    // Chores take their rows along the bottom first. They all have words on
    // them, and paper can overlap a little without anything being lost.
    int turn(DoorItem i) => switch (i.kind) {
      DoorKind.note => 0,
      DoorKind.chore => 1,
      DoorKind.month || DoorKind.slip => 2,
      DoorKind.bill => 3,
      DoorKind.clip => 4,
      DoorKind.photo => 5,
      DoorKind.sticky => 6,
      _ => 7,
    };
    final rest = fresh.where((i) => !settled.contains(i)).toList()
      ..sort((a, b) => turn(a).compareTo(turn(b)));
    for (final i in rest) {
      i.body.target = _freeSpot(i, settled);
      i.body.rest = switch (i.kind) {
        DoorKind.bill || DoorKind.slip || DoorKind.month => (_seed(i.id) - .5) * .13,
        DoorKind.note => -.04,
        DoorKind.clip => .03,
        DoorKind.chore => (_seed(i.id) - .5) * .1,
        _ => (_seed(i.id) - .5) * .2,
      };
      settled.add(i);
    }
    for (final i in fresh) {
      if (i.kind == DoorKind.tag) continue;
      i.body
        ..pin = i.body.target
        ..angle = i.body.rest;
      if (dropNew && !still) {
        final r = random ?? math.Random();
        final carry = carried.remove(i.id);
        i.body
          ..lift = carry ? 1.1 : 1.6
          ..pin = i.body.target - Offset(0, carry ? 0 : 46 + r.nextDouble() * 20)
          ..spin = (r.nextDouble() - .5) * (carry ? 2 : 5)
          ..grab()
          ..held = false;
      }
    }
  }

  void _layLetters(List<DoorItem> letters) {
    if (letters.isEmpty) return;
    const gap = 2.0;
    final limit = size.width - 32;
    const space = 14.0;
    final words = <List<DoorItem>>[];
    for (final l in letters) {
      if (words.isEmpty || l.startsWord) words.add([]);
      words.last.add(l);
    }
    double wide(List<DoorItem> w) =>
        w.fold(0.0, (a, l) => a + l.size.width * zoom + gap);
    final rows = <List<DoorItem>>[[]];
    var x = 0.0;
    for (final word in words) {
      if (rows.last.isNotEmpty) x += space;
      if (x + wide(word) > limit && rows.last.isNotEmpty) {
        rows.add([]);
        x = 0;
      }
      for (final l in word) {
        final w = l.size.width * zoom + gap;
        // Only a word longer than the door itself is broken.
        if (x + w > limit && rows.last.isNotEmpty) {
          rows.add([]);
          x = 0;
        }
        rows.last.add(l);
        x += w;
      }
    }
    var y = size.height * .022 + 8;
    for (final row in rows) {
      final gaps = row.skip(1).where((l) => l.startsWord).length * space;
      final total = wide(row) + gaps;
      // Never wider than the door, and not stretched thin either.
      var at = 18.0;
      final slack = math.min(11.0, (limit - total) / math.max(1, row.length));
      for (final l in row) {
        if (l.startsWord && l != row.first) at += space;
        final s = _seed('${l.id}${l._key}');
        l.body.target = Offset(
          at + l.pin.dx * zoom,
          y + l.pin.dy * zoom + (s - .5) * 9,
        );
        l.body.rest = (_seed('t${l.id}${l._key}') - .5) * .2;
        at += l.size.width * zoom + gap + slack;
      }
      y += letters.first.size.height * zoom + 2;
    }
  }

  /// Tries a grid of places and takes the one that covers the least.
  Offset _freeSpot(DoorItem item, List<DoorItem> others) {
    final s = item.size * zoom, pin = item.pin * zoom;
    final taken = [for (final o in others) restRect(o)];
    final low = item.kind == DoorKind.chore;
    final small = switch (item.kind) {
      DoorKind.sticker || DoorKind.loose || DoorKind.sticky || DoorKind.photo => true,
      _ => false,
    };
    // Chores line up in columns, so three names fit side by side on the
    // narrowest phone.
    final columns = low ? math.max(2, ((size.width - 8) / s.width).floor()) - 1 : 10;
    final reach = dropNew ? landing : 1.0;
    var best = keepOnDoor(item, Offset(size.width / 2, size.height / 2));
    var bestCost = double.infinity;
    for (var gy = 0; gy <= 24; gy++) {
      for (var gx = 0; gx <= columns; gx++) {
        final raw = Offset(
          (low ? 4 : 10) +
              pin.dx +
              (size.width - (low ? 8 : 20) - s.width) * gx / columns,
          8 + pin.dy + (size.height - 16 - s.height) * gy / 24,
        );
        final p = keepOnDoor(item, raw);
        final r = restRect(item, p);
        if (small && r.bottom > size.height * reach && gy > 0) continue;
        var cost = 0.0;
        for (final (n, t) in taken.indexed) {
          final hit = r.intersect(t);
          if (hit.width > 0 && hit.height > 0) {
            final covered = hit.width * hit.height / (s.width * s.height);
            // Covering someone's name is worse than overlapping paper.
            cost += covered *
                switch (others[n].kind) {
                  DoorKind.chore || DoorKind.letter || DoorKind.tag => 260,
                  _ => 100,
                };
          }
        }
        final down = p.dy / size.height;
        cost += (low ? 1 - down : down) * 9 + gx * .05;
        // Leave the badge alone if there is anywhere else to go.
        if (r.left < 70 && r.bottom > size.height - 44) cost += 3;
        if (cost < bestCost) {
          bestCost = cost;
          best = p;
        }
      }
    }
    return best;
  }

  Spot spotOf(DoorItem i) => Spot(
    id: i.id,
    x: i.body.target.dx / size.width,
    y: i.body.target.dy / size.height,
    tilt: i.body.rest,
    z: i.z,
  );

  // Hands --------------------------------------------------------------------

  DoorItem? hit(Offset p) {
    for (final i in painted.reversed) {
      final local = i.body.toLocal(p) / zoom + i.pin;
      final reach = i.kind == DoorKind.letter || i.kind == DoorKind.loose ? 5.0 : 2.0;
      if ((Offset.zero & i.size).inflate(reach).contains(local)) return i;
    }
    return null;
  }

  void grab(DoorItem i) {
    i.z = topZ + 1;
    i.body.grab();
    notifyListeners();
  }

  void dragTo(DoorItem i, Offset pin) {
    i.body.target = keepOnDoor(i, pin);
  }

  void drop(DoorItem i, Offset flick) {
    i
      ..placed = true
      ..body.rest = switch (i.kind) {
          DoorKind.letter || DoorKind.loose || DoorKind.sticker => true,
          _ => false,
        }
          ? (i.body.angle * .5 + ((random ?? math.Random()).nextDouble() - .5) * .1).clamp(-.3, .3)
          : (i.body.angle * .16 + ((random ?? math.Random()).nextDouble() - .5) * .07)
                .clamp(-.11, .11);
    i.body.release(flick, (p) => keepOnDoor(i, p));
    if (still) i.body.settle();
    notifyListeners();
  }

  /// The door is swinging: things on it are thrown outwards.
  void swing(double doorSpeed, double dt) {
    for (final i in _items.values) {
      final out = doorSpeed * doorSpeed * i.body.pin.dx * .45;
      i.body.jolt(-out * dt);
    }
  }

  bool step(double dt) {
    var moving = false;
    for (final i in _items.values) {
      if (i.body.step(dt)) moving = true;
      if (i.body.clacked) onClack?.call();
      if (i.flip.step(dt)) moving = true;
    }
    if (moving) notifyListeners();
    return moving;
  }

  /// For screens that want a still picture straight away.
  void settleAll() {
    for (final i in _items.values) {
      i.body.settle();
      i.flip.jump(i.flip.target);
    }
    notifyListeners();
  }

  void touch() => notifyListeners();

  @override
  void dispose() {
    for (final i in _items.values) {
      i._drop();
    }
    super.dispose();
  }
}

class DoorItemsPainter extends CustomPainter {
  DoorItemsPainter(this.world, {this.onTap}) : super(repaint: world);
  final DoorWorld world;
  final void Function(DoorItem)? onTap;

  @override
  void paint(Canvas canvas, Size size) {
    for (final i in world.painted) {
      paintItem(canvas, i, world.zoom);
      if (world.focused == i.id) _ring(canvas, i);
    }
  }

  static void paintItem(Canvas canvas, DoorItem i, double zoom) {
    final front = i.front;
    if (front == null) return;
    final b = i.body;
    final turn = i.flip.value * math.pi;
    final hop = math.sin(turn).abs() * .7;
    final lift = b.lift + hop;
    canvas.save();
    canvas.translate(b.pin.dx, b.pin.dy);
    canvas.rotate(b.angle);
    canvas.scale(zoom * (1 + lift.clamp(-.4, 1.6) * .045));
    switch (i.kind) {
      case DoorKind.bill:
      case DoorKind.note:
      case DoorKind.month:
      case DoorKind.slip:
      case DoorKind.sticky:
      case DoorKind.photo:
        final sheet = HangingSheet(
          size: i.size,
          pin: i.pin,
          bend: b.bend,
          curl: i.curl + b.lift.clamp(0, 1) * .25 + b.bend.abs() * .35,
          lift: b.lift,
        )..paintShadow(canvas);
        sheet.paint(canvas, front);
        switch (i.kind) {
          case DoorKind.note:
            paintCatMagnet(canvas, const Offset(0, 4), 29);
          case DoorKind.month:
            paintButtonMagnet(canvas, Offset.zero, 14, plastics[0], '');
          case DoorKind.sticky:
            // Held by its own glue.
            break;
          case DoorKind.photo:
            paintButtonMagnet(canvas, Offset.zero, 11, i.plastic, '');
          default:
            paintButtonMagnet(canvas, Offset.zero, 14, i.plastic, i.initial);
        }
      case DoorKind.letter:
      case DoorKind.loose:
      case DoorKind.sticker:
      case DoorKind.clip:
      case DoorKind.tag:
        _shadow(canvas, i, lift);
        canvas.translate(-i.pin.dx, -i.pin.dy);
        front.paintFlat(canvas);
      case DoorKind.chore:
        _shadow(canvas, i, lift);
        if (i.flip.isStill && i.flip.value % 1 == 0) {
          canvas.translate(-i.pin.dx, -i.pin.dy);
          (i.flip.value == 0 ? front : i.back!).paintFlat(canvas);
        } else {
          _turning(canvas, i, turn);
        }
    }
    canvas.restore();
  }

  static void _shadow(Canvas canvas, DoorItem i, double lift) {
    final s = i.shadow;
    if (s == null) return;
    final up = lift.clamp(0.0, 1.6);
    canvas.save();
    // Vinyl lies flat on the steel; magnets stand a few millimetres off it.
    final flat = i.kind == DoorKind.sticker;
    canvas.translate((flat ? .3 : 1.2) + up * 8, (flat ? .9 : 3.6) + up * 17);
    // Follows the magnet round, so the back casts a mirrored shadow.
    var squeeze = 1.0;
    if (i.kind == DoorKind.chore) {
      final c = math.cos(i.flip.value * math.pi);
      squeeze = c.abs() < .12 ? .12 : c;
    }
    canvas.scale(squeeze * (1 + up * .05), 1 + up * .05);
    canvas.translate(-i.pin.dx - shadowRoom, -i.pin.dy - shadowRoom);
    s.paintFlat(canvas, opacity: (flat ? .5 : 1) - up * (flat ? -.2 : .3));
    canvas.restore();
  }

  /// Mid-flip: a few slices of rubber between the two faces, in perspective.
  static void _turning(Canvas canvas, DoorItem i, double turn) {
    final showBack = math.cos(turn) < 0;
    final face = showBack ? i.back! : i.front!;
    const slices = 7;
    const thick = 7.0;
    for (var k = 0; k <= slices; k++) {
      final depth = (k / slices - .5) * thick * (showBack ? 1 : -1);
      final m = Matrix4.identity()
        ..setEntry(3, 2, .0035)
        ..rotateY(turn)
        // Back first, the visible face last.
        ..translateByDouble(0, 0, showBack ? depth : -depth, 1);
      canvas.save();
      canvas.transform(m.storage);
      if (showBack) canvas.scale(-1, 1);
      canvas.translate(-i.pin.dx, -i.pin.dy);
      if (k == slices) {
        face.paintFlat(canvas);
      } else {
        canvas.drawImageRect(
          face.image,
          Offset.zero &
              Size(face.image.width.toDouble(), face.image.height.toDouble()),
          const Offset(-Baked.pad, -Baked.pad) &
              Size(face.image.width / face.scale, face.image.height / face.scale),
          Paint()
            ..filterQuality = FilterQuality.low
            ..colorFilter = const ui.ColorFilter.mode(
              Color(0xFF2A2C3A),
              BlendMode.srcIn,
            ),
        );
      }
      canvas.restore();
    }
  }

  void _ring(Canvas canvas, DoorItem i) {
    canvas.save();
    canvas.translate(i.body.pin.dx, i.body.pin.dy);
    canvas.rotate(i.body.angle);
    canvas.scale(world.zoom);
    final r = RRect.fromRectAndRadius(
      (-i.pin & i.size).inflate(5),
      const Radius.circular(10),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = const Color(0xFFFFFFFF),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = biro,
    );
    canvas.restore();
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) => [
    for (final (n, i) in world.ordered.indexed)
      if (i.kind != DoorKind.letter)
        CustomPainterSemantics(
          rect: world.restRect(i),
          properties: SemanticsProperties(
            label: i.label,
            hint: i.action,
            button: true,
            sortKey: OrdinalSortKey(n.toDouble()),
            textDirection: TextDirection.ltr,
            onTap: onTap == null ? null : () => onTap!(i),
          ),
        ),
  ];

  @override
  bool shouldRepaint(DoorItemsPainter old) => old.world != world;

  @override
  bool shouldRebuildSemantics(DoorItemsPainter oldDelegate) => true;
}
