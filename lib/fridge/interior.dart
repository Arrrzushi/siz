import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/look.dart';
import '../theme/words.dart';
import '../widgets/controls.dart';
import 'art/glyphs.dart';
import 'art/grocery_art.dart';
import 'art/vector_art.dart';

/// Behind the door: the shopping list, standing on shelves. Things to buy are
/// dotted outlines; buying one fills it in.
class FridgeInterior extends StatelessWidget {
  const FridgeInterior({
    super.key,
    required this.items,
    required this.light,
    required this.onToggle,
    required this.onAdd,
    required this.onClear,
    required this.onAddBill,
    required this.onClose,
    this.leftInset = 0,
  });

  final List<ShoppingItem> items;

  /// 0 dark, 1 bulb fully on.
  final double light;
  final void Function(ShoppingItem) onToggle;
  final void Function(String) onAdd;
  final VoidCallback onClear;
  final VoidCallback onAddBill;
  final VoidCallback onClose;

  /// Room taken by the edge of the open door.
  final double leftInset;

  @override
  Widget build(BuildContext context) {
    final need = items.where((i) => !i.bought).length;
    final sorted = [
      ...items.where((i) => !i.bought),
      ...items.where((i) => i.bought),
    ];
    return CustomPaint(
      painter: _LinerPainter(light),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(leftInset + 18, 16, 10, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Shopping list', style: Type.heading.copyWith(fontSize: 22)),
                      const SizedBox(height: 2),
                      Text(
                        items.isEmpty
                            ? 'The shelves are bare.'
                            : need == 0
                            ? 'Everything is bought.'
                            : '$need to buy. Tap one when you have it.',
                        style: Type.small.copyWith(color: ink),
                      ),
                    ],
                  ),
                ),
                IconPress(
                  glyph: Glyph.close,
                  label: 'Close the fridge',
                  onTap: onClose,
                ),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final across = math.max(
                  2,
                  ((box.maxWidth - leftInset - 20) / 98).floor(),
                );
                final text = MediaQuery.textScalerOf(context).scale(13) / 13;
                final rowHeight = 92 + 34 * text.clamp(1.0, 1.8);
                final fit = (box.maxHeight / rowHeight).floor();
                final rows = math.max(
                  fit,
                  (sorted.length / across).ceil(),
                );
                return ListView.builder(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  itemCount: rows,
                  itemExtent: rowHeight,
                  itemBuilder: (context, row) {
                    final from = math.min(row * across, sorted.length);
                    final to = math.min(from + across, sorted.length);
                    return CustomPaint(
                      painter: _ShelfPainter(light, labelSpace: rowHeight - 92),
                      child: Padding(
                        padding: EdgeInsets.only(left: leftInset + 10, right: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var i = from; i < from + across; i++)
                              Expanded(
                                child: i < to
                                    ? _ShelfItem(
                                        key: ValueKey(sorted[i].id),
                                        item: sorted[i],
                                        onTap: () => onToggle(sorted[i]),
                                      )
                                    : const SizedBox(),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          _Crisper(
            leftInset: leftInset,
            anyBought: need < items.length,
            onAdd: onAdd,
            onClear: onClear,
            onAddBill: onAddBill,
          ),
        ],
      ),
    );
  }
}

class _ShelfItem extends StatefulWidget {
  const _ShelfItem({super.key, required this.item, required this.onTap});
  final ShoppingItem item;
  final VoidCallback onTap;

  @override
  State<_ShelfItem> createState() => _ShelfItemState();
}

class _ShelfItemState extends State<_ShelfItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: widget.item.bought ? 1 : 0,
  );

  @override
  void didUpdateWidget(_ShelfItem old) {
    super.didUpdateWidget(old);
    if (old.item.bought != widget.item.bought) {
      final to = widget.item.bought ? 1.0 : 0.0;
      if (MediaQuery.disableAnimationsOf(context)) {
        _c.value = to;
      } else {
        _c.animateTo(to, curve: Curves.linear);
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Press(
      onTap: widget.onTap,
      label: item.bought ? '${item.name}, bought' : '${item.name}, to buy',
      hint: item.bought ? 'Put it back on the list' : 'Mark as bought',
      toggled: item.bought,
      radius: 10,
      child: Column(
        children: [
          SizedBox(
            height: 88,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: CustomPaint(
                size: const Size.square(70),
                painter: _GroceryPainter(groceryArt(item.name), _c),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Container(
            constraints: const BoxConstraints(maxWidth: 92),
            padding: const EdgeInsets.fromLTRB(7, 2, 7, 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: const Color(0x2E1F2766)),
            ),
            child: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Type.small.copyWith(
                fontSize: 13,
                color: item.bought ? inkSoft : ink,
                fontWeight: item.bought ? FontWeight.w500 : FontWeight.w700,
                decoration: item.bought ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The outline gives way to the real thing, which lands with a small bounce.
class _GroceryPainter extends CustomPainter {
  _GroceryPainter(this.art, this.t) : super(repaint: t);
  final Art art;
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    canvas.scale(size.width / Art.grid);
    if (v < 1) {
      art.paintGhost(canvas, biro.withValues(alpha: 1 - v));
    }
    if (v > 0) {
      final fall = v < .55 ? math.pow(1 - v / .55, 2) * 18 : 0.0;
      final squash = v < .55
          ? 0.0
          : math.sin((v - .55) / .45 * math.pi) * .09 * (1 - v) * 2;
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(32, 61), width: 44, height: 5),
        Paint()
          ..color = Color.fromRGBO(31, 39, 102, .2 * v)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
      canvas.saveLayer(
        null,
        Paint()..color = Color.fromRGBO(255, 255, 255, math.min(1, v * 2.4)),
      );
      canvas.translate(32, 60 - fall.toDouble());
      canvas.scale(1 + squash, 1 - squash);
      canvas.translate(-32, -60);
      art.paint(canvas);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_GroceryPainter old) => old.art != art;
}

class _LinerPainter extends CustomPainter {
  const _LinerPainter(this.light);
  final double light;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    Color lit(int on, int off) =>
        Color.lerp(Color(0xFF000000 | off), Color(0xFF000000 | on), light)!;
    canvas.drawRect(
      r,
      Paint()
        ..shader = ui.Gradient.linear(
          r.topCenter,
          r.bottomCenter,
          [lit(0xF4FBFE, 0x4E5F78), lit(0xE2F0F7, 0x3E4D66), lit(0xC4DCE9, 0x2C3850)],
          const [0, .45, 1],
        ),
    );
    // Moulded side walls.
    for (final left in const [true, false]) {
      final edge = left ? 0.0 : size.width;
      final dir = left ? 1.0 : -1.0;
      canvas.drawRect(
        Rect.fromPoints(Offset(edge, 0), Offset(edge + 26 * dir, size.height)),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(edge, 0),
            Offset(edge + 26 * dir, 0),
            [lit(0x8FB3C9, 0x202A40).withValues(alpha: .75), const Color(0x00FFFFFF)],
          ),
      );
    }
    // The bulb, up at the back.
    if (light > 0) {
      final at = Offset(size.width * .62, 6);
      canvas.drawCircle(
        at,
        size.width * .95,
        Paint()
          ..shader = ui.Gradient.radial(at, size.width * .95, [
            Color.fromRGBO(255, 255, 255, .95 * light),
            Color.fromRGBO(255, 255, 255, .35 * light),
            const Color(0x00FFFFFF),
          ], const [0, .35, 1]),
      );
    }
  }

  @override
  bool shouldRepaint(_LinerPainter old) => old.light != light;
}

class _ShelfPainter extends CustomPainter {
  const _ShelfPainter(this.light, {required this.labelSpace});
  final double light;
  final double labelSpace;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height - labelSpace;
    final w = size.width;
    // Top surface of the glass, seen from slightly above.
    canvas.drawPath(
      Path()
        ..moveTo(20, y - 12)
        ..lineTo(w - 20, y - 12)
        ..lineTo(w, y)
        ..lineTo(0, y)
        ..close(),
      Paint()..color = Color.fromRGBO(190, 222, 232, .25 + .35 * light),
    );
    final edge = Rect.fromLTWH(0, y, w, 5);
    canvas.drawRect(
      edge,
      Paint()
        ..shader = ui.Gradient.linear(edge.topCenter, edge.bottomCenter, [
          Color.lerp(const Color(0xFF6F93A0), const Color(0xFFFFFFFF), light)!,
          Color.lerp(const Color(0xFF3C5864), const Color(0xFF7DB7B4), light)!,
        ]),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, y + 5, w, 16),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, y + 5),
          Offset(0, y + 21),
          const [Color(0x2B1F4A66), Color(0x001F4A66)],
        ),
    );
  }

  @override
  bool shouldRepaint(_ShelfPainter old) =>
      old.light != light || old.labelSpace != labelSpace;
}

/// The vegetable drawer, which is where new things go in.
class _Crisper extends StatefulWidget {
  const _Crisper({
    required this.leftInset,
    required this.anyBought,
    required this.onAdd,
    required this.onClear,
    required this.onAddBill,
  });
  final double leftInset;
  final bool anyBought;
  final void Function(String) onAdd;
  final VoidCallback onClear;
  final VoidCallback onAddBill;

  @override
  State<_Crisper> createState() => _CrisperState();
}

class _CrisperState extends State<_Crisper> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  void _add() {
    final names = _text.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty);
    if (names.isEmpty) {
      _focus.requestFocus();
      return;
    }
    for (final n in names) {
      widget.onAdd(n.length > 40 ? n.substring(0, 40) : n);
    }
    _text.clear();
    _focus.requestFocus();
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(widget.leftInset + 14, 12, 14, 12),
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF7FCFE), Color(0xFFD3E6EF)],
      ),
      border: Border(top: BorderSide(color: Color(0xFF9CC3CF), width: 2)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Field(
                controller: _text,
                focus: _focus,
                hint: 'Milk, eggs, coriander',
                semantic: 'Add to the shopping list',
                onSubmit: (_) => _add(),
              ),
            ),
            const SizedBox(width: 8),
            PressButton(label: 'Add', onTap: _add, compact: true),
          ],
        ),
        if (widget.anyBought)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(
              spacing: 18,
              children: [
                LinkButton(label: 'Make the bill', onTap: widget.onAddBill),
                LinkButton(label: 'Clear what is bought', onTap: widget.onClear),
              ],
            ),
          ),
      ],
    ),
  );
}

String shoppingSummary(List<ShoppingItem> items) {
  final need = items.where((i) => !i.bought).length;
  return need == 0 ? 'Nothing to buy' : '${plural(need, 'thing')} to buy';
}
