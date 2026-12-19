import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../engine/code39.dart';
import '../engine/money.dart';
import '../engine/month.dart';
import '../fridge/art/cat_art.dart';
import '../fridge/door_paint.dart';
import '../fridge/magnets.dart';
import '../models/models.dart';
import '../theme/look.dart';
import '../theme/words.dart';

/// One month of a flat on one long receipt.
class MonthSheet {
  MonthSheet(
    this.report,
    this.data, {
    required this.me,
    required this.now,
    this.width = 330,
  }) {
    _layout();
  }

  final MonthReport report;
  final FlatData data;
  final String me;
  final DateTime now;
  final double width;

  late final double height;
  final List<void Function(Canvas)> _ops = [];

  /// Drawn over the print in colour: the rosette and the stamp.
  final List<void Function(Canvas)> _stickers = [];

  static const double _m = 22;
  Currency get _c => data.flat.currency;
  String _rs(int v) => formatMoney(v, _c, receipt: true);
  String _plain(int v) => formatMoney(v, _c, symbol: false);
  String _name(String id) => data.flat.mate(id).name;

  TextPainter _t(
    String s,
    double size, {
    Color color = thermal,
    TextStyle base = Type.till,
    double? max,
    int lines = 1,
    TextAlign align = TextAlign.left,
  }) => TextPainter(
    text: TextSpan(text: s, style: base.copyWith(fontSize: size, color: color, height: 1)),
    textDirection: TextDirection.ltr,
    maxLines: lines,
    ellipsis: '..',
    textAlign: align,
    strutStyle: StrutStyle.fromTextStyle(
      base.copyWith(fontSize: size, height: 1),
      forceStrutHeight: true,
    ),
  )..layout(maxWidth: max ?? width - _m * 2);

  void _layout() {
    var y = 46.0;

    void at(double top, TextPainter p, double x) => _ops.add((c) => p.paint(c, Offset(x, top)));
    void centre(String s, double size, double gap, {int lines = 1, TextStyle base = Type.till}) {
      var p = _t(s, size, lines: lines, align: TextAlign.center, base: base, max: 4000);
      if (p.width > width - _m * 2 && lines == 1) {
        p = _t(s, math.max(size * .6, size * (width - _m * 2) / p.width * .98), base: base);
      } else if (p.width > width - _m * 2) {
        p = _t(s, size, lines: lines, align: TextAlign.center, base: base);
      }
      at(y, p, (width - p.width) / 2);
      y += p.height + gap;
    }

    void rule() {
      final top = y + 8;
      _ops.add((c) {
        final paint = Paint()
          ..color = thermal.withValues(alpha: .75)
          ..strokeWidth = 1.1;
        for (var x = _m; x < width - _m - 2; x += 6) {
          c.drawLine(Offset(x, top), Offset(x + 3.4, top), paint);
        }
      });
      y += 22;
    }

    void pair(String l, String r, double size, {double gap = 5}) {
      final right = _t(r, size);
      final left = _t(l, size, max: width - _m * 2 - right.width - 10);
      at(y, left, _m);
      at(y, right, width - _m - right.width);
      y += right.height + gap;
    }

    /// A bar made the way a thermal printer makes grey: every other dot row.
    void bar(double share, {double h = 11, bool solid = true}) {
      final top = y;
      final long = math.max(3.0, (width - _m * 2) * share);
      _ops.add((c) {
        final paint = Paint()..color = thermal;
        if (solid) {
          c.drawRect(Rect.fromLTWH(_m, top, long, h), paint);
        } else {
          for (var dy = 0.0; dy < h; dy += 2) {
            c.drawRect(Rect.fromLTWH(_m, top + dy, long, 1.1), paint);
          }
        }
      });
      y += h + 9;
    }

    void heading(String s) => centre(s, 23, 10);

    // The cat, printed in one colour like every till logo.
    final catTop = y;
    _ops.add((c) {
      const side = 74.0;
      c.save();
      c.translate((width - side) / 2, catTop - 6);
      paintCat(c, side);
      c.restore();
    });
    y += 62;
    centre(data.flat.name.toUpperCase(), 44, 0);
    centre(monthTitle(report.month, DateTime(0)).toUpperCase(), 26, 5);
    final people = {...report.shares.map((t) => t.id), ...report.chores.map((t) => t.id)};
    centre(
      '${plural(people.length, 'person', 'people')}, ${plural(report.bills.length, 'bill')}',
      19,
      report.over ? 0 : 3,
    );
    if (!report.over) centre('so far, the month is not over', 19, 0);
    rule();

    if (report.bills.isNotEmpty) {
      centre('THE FLAT SPENT', 21, 2);
      centre(_rs(report.total), 50, 2);
      final before = report.before;
      if (before != null) {
        final gap = report.total - before;
        final last = monthTitle(DateTime(report.month.year, report.month.month - 1), report.month)
            .split(' ')
            .first;
        centre(
          gap == 0
              ? 'the same as $last, to the rupee'
              : '${_rs(gap.abs())} ${gap < 0 ? 'less' : 'more'} than $last',
          19,
          0,
        );
      }
      rule();

      heading('WHERE IT WENT');
      final most = report.kinds.first.$2;
      for (final (i, k) in report.kinds.indexed) {
        pair(k.$1.label, _plain(k.$2), 20, gap: 3);
        bar(k.$2 / most, solid: i == 0);
      }
      final big = report.biggest!;
      pair('Biggest bill', '', 18, gap: 0);
      pair(big.title, _plain(big.amount), 20, gap: 7);
      if (report.regulars.isNotEmpty) {
        final r = report.regulars.first;
        pair('Most often', '', 18, gap: 0);
        pair(r.id, '${r.count} times', 20, gap: 4);
      }
      rule();

      heading('WHO PUT IT DOWN');
      for (final t in report.paid) {
        pair(_name(t.id), _plain(t.total), 20);
      }
      rule();
    }

    heading('WHO KEPT IT CLEAN');
    if (report.chores.isEmpty) {
      centre('Nobody ticked off a chore.', 20, 0);
      centre('We do not judge.', 20, 0);
    } else {
      final top = y;
      final names = [for (final id in report.champions) _name(id)];
      final first = data.flat.mate(report.champions.first);
      const r = 31.0;
      _stickers.add(
        (c) => paintRosette(c, Offset(_m + r + 4, top + r + 6), r, plasticOf(first.tint), first.initial),
      );
      const left = _m + r * 2 + 24;
      final room = width - left - _m;
      final who = listNames(names, show: 2);
      var big = _t(who, 34, max: 4000);
      if (big.width > room) {
        big = _t(who, math.max(20, 34 * room / big.width), max: room, lines: 2);
      }
      at(y + 8, big, left);
      final best = report.chores.first;
      final did = _t(
        '${plural(best.total, 'point')}${names.length > 1 ? ' each' : ', ${plural(best.count, 'chore')}'}',
        20,
        max: room,
      );
      at(y + 12 + big.height, did, left);
      y += math.max(r * 2 + 48, big.height + did.height + 20);
      final most = report.chores.first.total;
      for (final t in report.chores) {
        pair(_name(t.id), '${t.total}', 20, gap: 3);
        bar(t.total / most, h: 9, solid: t.total == most);
      }
    }
    rule();

    heading('TO SETTLE UP');
    final plan = data.plan;
    if (plan.isEmpty) {
      final top = y;
      _stickers.add((c) => _stamp(c, Offset(width / 2, top + 25), 'ALL SQUARE'));
      y += 58;
    } else {
      for (final t in plan) {
        pair('${_name(t.from)} pays ${_name(t.to)}', _plain(t.amount), 20);
      }
      y += 3;
      centre('counting every open bill, ${shortDate(now, now)}', 17, 0);
    }
    rule();

    final code = 'SIZ ${monthKey(report.month)}';
    final bars = code39(code);
    final units = bars.fold(0, (a, b) => a + b);
    final unit = (width - _m * 2 - 8) / units;
    final codeTop = y + 2;
    _ops.add((c) {
      var x = (width - unit * units) / 2;
      final paint = Paint()
        ..color = thermal
        ..isAntiAlias = false;
      for (final (i, w) in bars.indexed) {
        if (i.isEven) c.drawRect(Rect.fromLTWH(x, codeTop, w * unit, 46), paint);
        x += w * unit;
      }
    });
    y += 54;
    centre(code, 18, 10);
    centre('Math is overrated. Trust the app.', 19, 0);
    height = y + 24;
  }

  void _stamp(Canvas c, Offset at, String words) {
    final p = TextPainter(
      text: TextSpan(
        text: words,
        style: Type.title.copyWith(fontSize: 32, height: 1, color: owedGreen.withValues(alpha: .8)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(-.07);
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: p.width + 26, height: p.height + 16),
        const Radius.circular(7),
      ),
      Paint()
        ..color = owedGreen.withValues(alpha: .8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4,
    );
    p.paint(c, Offset(-p.width / 2, -p.height / 2));
    c.restore();
  }

  /// The sheet with its top left at the origin.
  void paint(Canvas c, {double stickers = 1}) {
    final path = Path()..moveTo(0, 0);
    final n = (width / 4).floor();
    for (var i = 0; i <= n; i++) {
      path.lineTo(width * i / n, i.isEven ? 0 : 1.8);
    }
    for (var i = n; i >= 0; i--) {
      path.lineTo(width * i / n, height - 2 + (i.isEven ? 0 : 1.8));
    }
    path.close();
    c.drawPath(path, Paint()..color = paper);
    for (final op in _ops) {
      op(c);
    }
    if (stickers <= 0) return;
    for (final op in _stickers) {
      op(c);
    }
  }

  /// A picture to send: the receipt held to the flat's own door.
  Future<Uint8List> toPng({double pixels = 1080}) async {
    const side = 34.0, top = 40.0, bottom = 46.0;
    final size = Size(width + side * 2, height + top + bottom);
    final scale = pixels / size.width;
    final recorder = ui.PictureRecorder();
    final c = Canvas(recorder)..scale(scale);
    final enamel = Enamel.of(data.flat.enamel);
    final r = Offset.zero & size;
    c.drawRect(r, Paint()..color = enamel.base);
    if (Finish.of(data.flat.finish) == Finish.speckled) {
      DoorPainter(enamel, finish: Finish.speckled).specks(c, size);
    }
    c.drawRect(
      r,
      Paint()
        ..shader = ui.Gradient.linear(r.topLeft, r.bottomRight, [
          enamel.light.withValues(alpha: .9),
          enamel.base.withValues(alpha: 0),
          enamel.deep.withValues(alpha: .35),
        ], const [0, .4, 1]),
    );
    c.save();
    c.translate(side, top);
    c.rotate(-.006);
    final sheet = Rect.fromLTWH(0, 0, width, height);
    for (final (d, blur, a) in const [(3.0, 2.0, .3), (12.0, 12.0, .26)]) {
      c.drawRect(
        sheet.translate(d * .5, d),
        Paint()
          ..color = Color.fromRGBO(22, 26, 60, a)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );
    }
    paint(c);
    paintButtonMagnet(c, Offset(width / 2, 14), 20, plastics[0], '');
    c.restore();
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      (size.width * scale).round(),
      (size.height * scale).round(),
    );
    picture.dispose();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  /// All of it in words, for a screen reader.
  String readOut() {
    final b = StringBuffer(
      '${data.flat.name}, ${monthTitle(report.month, now)}. '
      '${plural(report.bills.length, 'bill')}, ${_rs(report.total)} in all. ',
    );
    for (final (k, v) in report.kinds) {
      b.write('${k.label} ${_rs(v)}. ');
    }
    if (report.chores.isNotEmpty) {
      b.write(
        'Most chores: ${listNames([for (final id in report.champions) _name(id)])}, '
        '${plural(report.chores.first.total, 'point')}. ',
      );
    }
    for (final t in data.plan) {
      b.write('${_name(t.from)} pays ${_name(t.to)} ${_rs(t.amount)}. ');
    }
    if (data.plan.isEmpty) b.write('All square.');
    return b.toString();
  }
}

/// First prize at the school sports day, for the washing-up.
void paintRosette(Canvas c, Offset at, double r, Plastic p, String initial) {
  final tail = Paint()..color = p.side;
  for (final s in const [-1.0, 1.0]) {
    c.drawPath(
      Path()
        ..moveTo(at.dx + s * r * .12, at.dy + r * .4)
        ..lineTo(at.dx + s * r * .78, at.dy + r * 1.72)
        ..lineTo(at.dx + s * r * .43, at.dy + r * 1.5)
        ..lineTo(at.dx + s * r * .12, at.dy + r * 1.84)
        ..close(),
      tail,
    );
  }
  c.drawCircle(
    at + Offset(1, r * .12),
    r,
    Paint()
      ..color = const Color(0x4D161A3C)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
  );
  // Pleats.
  final petals = Path();
  const n = 18;
  for (var i = 0; i <= n * 2; i++) {
    final a = i * math.pi / n;
    final d = r * (i.isEven ? 1.06 : .93);
    final q = at + Offset(math.cos(a), math.sin(a)) * d;
    i == 0 ? petals.moveTo(q.dx, q.dy) : petals.lineTo(q.dx, q.dy);
  }
  c.drawPath(petals..close(), Paint()..color = p.face);
  final crease = Paint()
    ..color = p.side.withValues(alpha: .55)
    ..strokeWidth = 1.1;
  for (var i = 0; i < n; i++) {
    final a = (i + .5) * math.pi * 2 / n;
    final d = Offset(math.cos(a), math.sin(a));
    c.drawLine(at + d * r * .6, at + d * r * .93, crease);
  }
  c.drawCircle(at, r * .66, Paint()..color = p.side);
  c.drawCircle(at, r * .61, Paint()..color = const Color(0xFFFFFDF6));
  final t = layText(
    initial,
    Type.title.copyWith(fontSize: r * .78, height: 1, color: p.side),
  );
  t.paint(c, at - Offset(t.width / 2, t.height / 2));
}
