import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/money.dart';
import '../engine/month.dart';
import '../models/models.dart';
import '../theme/look.dart';
import '../theme/words.dart';

/// What stands in the printer while nobody is typing.
class IdleSheet {
  IdleSheet._(this.width, this.label);

  final double width;

  /// The same thing in words.
  final String label;
  double height = 18;
  final List<void Function(Canvas)> _ops = [];
  static const double _m = 18;

  /// Three lines to copy, for somebody who has not done this before.
  factory IdleSheet.tips(double width, {required String other, required String currency}) {
    final s = IdleSheet._(
      width,
      'Say it like you would text it. For example: momos 600 with $other. Rent 48000 every month.',
    );
    s
      .._centre('SAY IT LIKE YOU', 23, 0)
      .._centre('WOULD TEXT IT', 23, 8)
      .._rule()
      .._centre('momos 600 with $other', 19, 7)
      .._centre('cab 340, $other paid', 19, 7)
      .._centre('rent 48000 every month', 19, 7)
      .._centre('milk 60 yesterday', 19, 22);
    return s;
  }

  /// The month as it stands.
  factory IdleSheet.month(double width, MonthReport r, FlatData data) {
    final c = data.flat.currency;
    final name = monthTitle(r.month, r.month);
    final total = formatMoney(r.total, c, receipt: true);
    final s = IdleSheet._(width, '$name so far, $total. Print the whole month');
    s
      .._centre('${name.toUpperCase()} SO FAR', 23, 4)
      .._centre(total, 40, 6)
      .._rule();
    final most = r.kinds.isEmpty ? 1 : r.kinds.first.$2;
    for (final (i, (kind, sum)) in r.kinds.take(4).indexed) {
      s
        .._pair(kind.label, formatMoney(sum, c, symbol: false), 18)
        .._bar(sum / most, solid: i == 0);
    }
    s._rule();
    if (r.chores.isNotEmpty) {
      final best = r.chores.first;
      final names = listNames([for (final id in r.champions) data.flat.mate(id).name], show: 2);
      s
        .._pair('Most chores', '', 18)
        .._pair(names, plural(best.total, 'point'), 20)
        .._rule();
    }
    s._pen('print the whole month');
    return s;
  }

  TextPainter _t(String s, double size, {TextStyle base = Type.till, double max = double.infinity}) =>
      TextPainter(
        text: TextSpan(text: s, style: base.copyWith(fontSize: size, height: 1)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '..',
      )..layout(maxWidth: max);

  void _centre(String s, double size, double gap) {
    final room = width - _m * 2;
    var p = _t(s, size);
    if (p.width > room) p = _t(s, math.max(13, size * room / p.width * .98), max: room);
    final top = height;
    _ops.add((c) => p.paint(c, Offset((width - p.width) / 2, top)));
    height += p.height + gap;
  }

  void _pair(String l, String r, double size) {
    final right = _t(r, size);
    final left = _t(l, size, max: width - _m * 2 - right.width - 8);
    final top = height;
    _ops.add((c) {
      left.paint(c, Offset(_m, top));
      right.paint(c, Offset(width - _m - right.width, top));
    });
    height += left.height + 3;
  }

  void _bar(double share, {required bool solid}) {
    final top = height;
    final long = math.max(3.0, (width - _m * 2) * share);
    _ops.add((c) {
      final paint = Paint()..color = thermal;
      if (solid) {
        c.drawRect(Rect.fromLTWH(_m, top, long, 8), paint);
      } else {
        for (var y = 0.0; y < 8; y += 2) {
          c.drawRect(Rect.fromLTWH(_m, top + y, long, 1.1), paint);
        }
      }
    });
    height += 15;
  }

  void _rule() {
    final top = height + 4;
    _ops.add((c) {
      final paint = Paint()
        ..color = thermal.withValues(alpha: .75)
        ..strokeWidth = 1.1;
      for (var x = _m; x < width - _m - 2; x += 6) {
        c.drawLine(Offset(x, top), Offset(x + 3.4, top), paint);
      }
    });
    height += 15;
  }

  void _pen(String s) {
    final p = _t(s, 18, base: Type.hand, max: width - _m * 2);
    final top = height;
    _ops.add((c) {
      final x = (width - p.width) / 2;
      p.paint(c, Offset(x, top));
      c.drawPath(
        Path()
          ..moveTo(x, top + p.height + 1)
          ..quadraticBezierTo(width / 2, top + p.height - 1.5, x + p.width, top + p.height + .5),
        Paint()
          ..color = biro
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
    });
    height += p.height + 16;
  }

  void paint(Canvas c) {
    final path = Path()..moveTo(0, 0);
    final n = (width / 4).floor();
    for (var i = 0; i <= n; i++) {
      path.lineTo(width * i / n, i.isEven ? 0 : 1.8);
    }
    path
      ..lineTo(width, height + 40)
      ..lineTo(0, height + 40)
      ..close();
    c.drawPath(path, Paint()..color = paper);
    for (final op in _ops) {
      op(c);
    }
  }
}
