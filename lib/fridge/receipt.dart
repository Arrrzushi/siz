import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../engine/money.dart';
import '../engine/split.dart';
import '../models/models.dart';
import '../theme/look.dart';
import '../theme/words.dart';
import 'paper.dart';

class TillLine {
  const TillLine(this.left, this.right, {this.ticked = false});
  final String left;
  final String right;
  final bool ticked;
}

/// What is printed on one receipt.
class ReceiptText {
  const ReceiptText({
    required this.id,
    required this.title,
    required this.date,
    required this.payer,
    required this.lines,
    required this.total,
    required this.note,
    required this.stubLabel,
    required this.stubAmount,
    required this.paid,
    this.items = const [],
  });

  final String id;
  final String title;
  final String date;
  final String payer;
  final List<TillLine> lines;
  final String total;
  final String note;

  /// What was bought, if it came from the shopping list.
  final List<String> items;

  /// Null once there is nothing left for this person to tear off.
  final String? stubLabel;
  final String stubAmount;
  final bool paid;

  bool get hasStub => stubLabel != null;

  factory ReceiptText.of(
    Bill bill,
    Flat flat, {
    required String me,
    required DateTime now,
  }) {
    final c = flat.currency;
    String till(int v) => formatMoney(v, c, receipt: true, exact: true);
    final mine = bill.open[me];
    final owedToMe = bill.paidBy == me ? bill.openTotal : 0;
    return ReceiptText(
      id: bill.id,
      title: bill.title,
      date: tillDate(bill.on),
      payer: 'Paid by ${bill.paidBy == me ? 'you' : flat.mate(bill.paidBy).name}',
      lines: [
        for (final e in bill.shares.entries)
          if (e.value > 0)
            TillLine(
              e.key == me ? 'You' : flat.mate(e.key).name,
              formatMoney(e.value, c, symbol: false, exact: true),
              ticked: bill.isCleared(e.key),
            ),
      ],
      total: till(bill.amount),
      note: bill.note,
      stubLabel: mine != null
          ? 'You owe'
          : owedToMe > 0
          ? 'Owed to you'
          : null,
      stubAmount: till(mine ?? owedToMe),
      paid: bill.isSettled,
      items: bill.items,
    );
  }

  /// What the till shows while a line is still being typed. Missing pieces are
  /// left as dashes, and an even split takes one line instead of eight.
  factory ReceiptText.draft({
    required String id,
    required String title,
    required DateTime on,
    required String payer,
    required Flat flat,
    required String me,
    Bill? bill,
    String note = '',
    List<String> items = const [],
    bool everyLine = false,
  }) {
    final c = flat.currency;
    String plain(int v) => formatMoney(v, c, symbol: false, exact: true);
    final shares = {...?bill?.shares}..removeWhere((_, v) => v == 0);
    final low = shares.values.fold<int?>(null, (m, v) => m == null || v < m ? v : m) ?? 0;
    final even = shares.values.every((v) => v - low <= 1);
    return ReceiptText(
      id: id,
      title: title.isEmpty ? '. . . . . .' : title,
      date: tillDate(on),
      payer: 'Paid by ${payer == me ? 'you' : flat.mate(payer).name}',
      lines: shares.isEmpty
          ? const []
          : even && !everyLine && shares.length > 2
          ? [TillLine('${shares.length} x', plain(low))]
          : [
              for (final e in shares.entries)
                TillLine(e.key == me ? 'You' : flat.mate(e.key).name, plain(e.value)),
            ],
      total: bill == null ? '-----' : formatMoney(bill.amount, c, receipt: true, exact: true),
      note: note,
      stubLabel: null,
      stubAmount: '',
      paid: false,
      items: items,
    );
  }

  String get key =>
      '$title|$date|$payer|${lines.map((l) => '${l.left}${l.right}${l.ticked}').join()}'
      '|$total|$note|$stubLabel|$stubAmount|$paid|${items.join(',')}';
}

/// Lays out and draws a receipt at a given width. The small one for the door
/// leaves out the line for each person.
class ReceiptSheet {
  ReceiptSheet(
    this.text, {
    required this.width,
    required this.large,
    this.zoom = 1,
    this.top,
  }) {
    _layout();
  }

  final ReceiptText text;
  final double width;
  final bool large;
  final double zoom;

  /// Where the printing starts. Normally it leaves room for the magnet.
  final double? top;

  /// The magnet sits here.
  Offset get pin => Offset(width / 2, large ? 18 : 13);

  late final double bodyHeight;
  late final double stubHeight = text.hasStub ? (large ? 112 : 56 * zoom) : 0;
  double get height => bodyHeight + stubHeight;

  final List<void Function(Canvas)> _ops = [];
  late final double _m = large ? 22 : 9;

  TextPainter _type(
    String s, {
    double size = 16,
    Color color = thermal,
    TextStyle base = Type.till,
    double? max,
    int lines = 1,
    TextAlign align = TextAlign.left,
  }) => TextPainter(
    text: TextSpan(
      text: s,
      style: base.copyWith(fontSize: size * zoom, color: color),
    ),
    textDirection: TextDirection.ltr,
    maxLines: lines,
    ellipsis: '..',
    textAlign: align,
    // A name in another script keeps the line where the others are.
    strutStyle: StrutStyle.fromTextStyle(
      base.copyWith(fontSize: size * zoom),
      forceStrutHeight: true,
    ),
  )..layout(maxWidth: math.max(8, max ?? width - _m * 2));

  void _layout() {
    final s = large ? 21.0 : 16.0;
    var y = top ?? (large ? 44.0 : 29.0);

    void centre(TextPainter p, double gap) {
      final top = y;
      _ops.add((c) => p.paint(c, Offset((width - p.width) / 2, top)));
      y += p.height + gap;
    }

    void rule(double gap) {
      final top = y;
      _ops.add((c) {
        final paint = Paint()
          ..color = thermal.withValues(alpha: .75)
          ..strokeWidth = 1.1;
        for (var x = _m; x < width - _m - 2; x += 6) {
          c.drawLine(Offset(x, top), Offset(x + 3.4, top), paint);
        }
      });
      y += gap;
    }

    void pair(String l, String r, double size, {bool ticked = false}) {
      final right = _type(r, size: size);
      final room = width - _m * 2 - right.width - 7;
      var left = _type(l, size: size);
      var top = y;
      if (left.width > room && l == 'TOTAL') {
        // A very long total gets a line of its own, as it would on a till.
        _ops.add((c) => left.paint(c, Offset(_m, top)));
        y += left.height + 1;
        final below = y;
        _ops.add((c) => right.paint(c, Offset(width - _m - right.width, below)));
        y += right.height + 3;
        return;
      }
      left = _type(l, size: size, max: room);
      _ops.add((c) {
        left.paint(c, Offset(_m, top));
        right.paint(c, Offset(width - _m - right.width, top));
        if (ticked) {
          final x = _m + left.width + 8;
          final h = left.height;
          c.drawPath(
            Path()
              ..moveTo(x, top + h * .5)
              ..lineTo(x + h * .24, top + h * .78)
              ..lineTo(x + h * .72, top + h * .02),
            Paint()
              ..color = biro
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.1
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round,
          );
        }
      });
      y += math.max(left.height, right.height) + (large ? 6 : 2);
    }

    centre(
      _type(
        text.title.toUpperCase(),
        size: large ? 34 : 23,
        lines: 2,
        align: TextAlign.center,
      ),
      large ? 6 : 2,
    );
    centre(_type(text.date, size: s), large ? 4 : 1);
    centre(_type(text.payer, size: s), large ? 14 : 6);
    rule(large ? 12 : 6);
    if (text.items.isNotEmpty) {
      final list = text.items.join(', ');
      final p = _type(
        '${list[0].toUpperCase()}${list.substring(1).toLowerCase()}',
        size: large ? 19 : 14.5,
        lines: large ? 6 : 2,
      );
      final top = y;
      _ops.add((c) => p.paint(c, Offset(_m, top)));
      y += p.height + (large ? 10 : 5);
      rule(large ? 12 : 5);
    }
    if (large && text.lines.isNotEmpty) {
      for (final l in text.lines) {
        pair(l.left, l.right, s, ticked: l.ticked);
      }
      y += 4;
      rule(12);
    }
    pair('TOTAL', text.total, large ? 28 : 17);
    if (text.note.isNotEmpty) {
      y += large ? 8 : 1;
      final p = _type(
        text.note,
        base: Type.hand,
        size: large ? 20 : 14.5,
        color: biro,
        lines: large ? 4 : 2,
        max: width - _m * 2 - 6,
      );
      final top = y;
      _ops.add((c) {
        c.save();
        c.translate(_m + 4, top + 4);
        c.rotate(-0.035);
        p.paint(c, Offset.zero);
        c.restore();
      });
      y += p.height + (large ? 8 : 3);
    }
    if (text.paid) {
      final p = TextPainter(
        text: TextSpan(
          text: 'PAID',
          style: Type.title.copyWith(
            fontSize: (large ? 46 : 27) * zoom,
            color: owedGreen.withValues(alpha: .72),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final at = Offset(width * .5, large ? 96 : 60);
      _ops.add((c) {
        c.save();
        c.translate(at.dx, at.dy);
        c.rotate(-0.2);
        final box = Rect.fromCenter(
          center: Offset.zero,
          width: p.width + 18,
          height: p.height + 6,
        );
        c.drawRRect(
          RRect.fromRectAndRadius(box, const Radius.circular(6)),
          Paint()
            ..color = owedGreen.withValues(alpha: .72)
            ..style = PaintingStyle.stroke
            ..strokeWidth = large ? 4 : 2.6,
        );
        p.paint(c, Offset(-p.width / 2, -p.height / 2));
        c.restore();
      });
    }
    bodyHeight = y + (large ? 14 : 6);
  }

  /// The tear line. The same seed is used for both halves so they match.
  List<Offset> _perforation() {
    final r = math.Random(turnFromId(text.id));
    return [
      for (var x = 0.0; x <= width + 1; x += 4)
        Offset(math.min(x, width), (r.nextDouble() - .5) * (large ? 3.4 : 2.2)),
    ];
  }

  void _cutterEdge(Path path, double y, {required bool leftToRight}) {
    // The zigzag a till's cutter leaves.
    const tooth = 4.0;
    final n = (width / tooth).floor();
    for (var i = 0; i <= n; i++) {
      final k = leftToRight ? i : n - i;
      path.lineTo(width * k / n, y + (k.isEven ? 0 : 1.8));
    }
  }

  void _sheet(Canvas c, Path path) {
    c.drawPath(path, Paint()..color = paper);
  }

  void paintBody(Canvas c, {required bool torn}) {
    final path = Path()..moveTo(0, 0);
    _cutterEdge(path, 0, leftToRight: true);
    if (torn) {
      for (final p in _perforation().reversed) {
        path.lineTo(p.dx, bodyHeight + p.dy);
      }
    } else {
      path
        ..lineTo(width, bodyHeight + .5)
        ..lineTo(0, bodyHeight + .5);
    }
    path.close();
    _sheet(c, path);
    c.save();
    c.clipPath(path);
    for (final op in _ops) {
      op(c);
    }
    if (torn) {
      // Bare fibres along the tear.
      final edge = Path();
      for (final (i, p) in _perforation().indexed) {
        i == 0
            ? edge.moveTo(p.dx, bodyHeight + p.dy)
            : edge.lineTo(p.dx, bodyHeight + p.dy);
      }
      c.drawPath(
        edge,
        Paint()
          ..color = const Color(0x2E404468)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    c.restore();
  }

  /// Drawn with its own top left at the origin.
  void paintStub(Canvas c, {required bool torn}) {
    final path = Path();
    if (torn) {
      for (final (i, p) in _perforation().indexed) {
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
    } else {
      path
        ..moveTo(0, -.5)
        ..lineTo(width, -.5);
    }
    path.lineTo(width, stubHeight - 2);
    _cutterEdge(path, stubHeight - 2, leftToRight: false);
    path.close();
    _sheet(c, path);
    final label = _type(text.stubLabel ?? '', size: large ? 22 : 16);
    final full = large ? 40.0 : 22.0;
    final room = width - _m * 2;
    final wide = _type(text.stubAmount, size: full, max: double.infinity).width;
    final amount = _type(
      text.stubAmount,
      size: wide > room ? full * room / wide * .98 : full,
    );
    if (large) {
      label.paint(c, Offset((width - label.width) / 2, 20));
      amount.paint(c, Offset((width - amount.width) / 2, 48));
    } else {
      label.paint(c, Offset((width - label.width) / 2, 5));
      amount.paint(c, Offset((width - amount.width) / 2, 5 + label.height));
    }
    if (!torn) paintPerforation(c, 0, width);
  }

  void paintPerforation(Canvas c, double from, double to) {
    final hole = Paint()..color = const Color(0xFFA9AEC2);
    for (var x = from + 4; x < to - 2; x += large ? 7.5 : 6) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, -.8, large ? 4 : 3, 1.6),
          const Radius.circular(1),
        ),
        hole,
      );
    }
  }

  Baked bake(double scale) => Baked.draw(Size(width, height), scale, (c) {
    paintBody(c, torn: !text.hasStub);
    if (text.hasStub) {
      c.translate(0, bodyHeight);
      paintStub(c, torn: false);
    }
  });

  Baked bakeBody(double scale) => Baked.draw(
    Size(width, bodyHeight + 3),
    scale,
    (c) => paintBody(c, torn: true),
  );

  Baked bakeStub(double scale) => Baked.draw(
    Size(width, stubHeight),
    scale,
    (c) => paintStub(c, torn: true),
  );
}
