import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../fridge/art/glyphs.dart';
import '../fridge/magnets.dart';
import '../kitchen/wall.dart';
import '../models/models.dart';
import '../theme/look.dart';

/// Tap target with a visible focus ring, the right cursor and a label for
/// screen readers. Every tappable thing in the app goes through this.
class Press extends StatefulWidget {
  const Press({
    super.key,
    required this.onTap,
    required this.child,
    this.label,
    this.hint,
    this.selected,
    this.toggled,
    this.radius = 12,
    this.builder,
    this.autofocus = false,
  });

  final VoidCallback? onTap;
  final Widget child;

  /// Replaces the text inside for screen readers when set.
  final String? label;
  final String? hint;
  final bool? selected;
  final bool? toggled;
  final double radius;
  final bool autofocus;

  /// Lets a child react to being held down.
  final Widget Function(BuildContext, bool down, Widget child)? builder;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool _down = false;
  bool _ring = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    Widget child = widget.child;
    if (widget.builder != null) child = widget.builder!(context, _down, child);
    if (widget.label != null) child = ExcludeSemantics(child: child);
    return Semantics(
      button: true,
      enabled: on,
      label: widget.label,
      hint: widget.hint,
      selected: widget.selected,
      toggled: widget.toggled,
      child: FocusableActionDetector(
        enabled: on,
        autofocus: widget.autofocus,
        mouseCursor: on ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onShowFocusHighlight: (v) => setState(() => _ring = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: on ? (_) => _set(true) : null,
          onTapCancel: on ? () => _set(false) : null,
          onTapUp: on ? (_) => _set(false) : null,
          onTap: widget.onTap,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius + 3),
              border: _ring
                  ? Border.all(color: biro, width: 3, strokeAlign: BorderSide.strokeAlignOutside)
                  : null,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// The one loud button on a screen. It is a slab of magnet plastic, and it
/// goes down when pressed.
class PressButton extends StatelessWidget {
  const PressButton({
    super.key,
    required this.label,
    required this.onTap,
    this.quiet = false,
    this.compact = false,
    this.wide = false,
    this.glyph,
    this.danger = false,
    this.bright = false,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool quiet;
  final bool compact;
  final bool wide;
  final Glyph? glyph;
  final bool danger;

  /// Till red, for the main button on a dark ground.
  final bool bright;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null && !busy;
    final face = !on
        ? const Color(0xFFD9DCE8)
        : quiet
        ? Colors.white
        : danger || bright
        ? oweRed
        : ink;
    final side = !on
        ? const Color(0xFFB9BED2)
        : quiet
        ? const Color(0xFFAEB4CF)
        : danger || bright
        ? const Color(0xFF6F1A0A)
        : const Color(0xFF0C1238);
    final text = !on
        ? inkSoft
        : quiet
        ? (danger ? oweRed : ink)
        : Colors.white;
    const depth = 4.0;
    return Press(
      onTap: on ? onTap : null,
      label: busy ? '$label, working' : label,
      radius: 14,
      builder: (context, down, child) => TweenAnimationBuilder<double>(
        tween: Tween(end: down ? 1 : 0),
        duration: Duration(milliseconds: down ? 50 : 140),
        curve: Curves.easeOut,
        builder: (context, t, _) => CustomPaint(
          painter: _SlabPainter(face, side, depth, t, outline: quiet && on),
          child: Padding(
            padding: EdgeInsets.only(top: t * (depth - 1), bottom: depth - t * (depth - 1)),
            child: child,
          ),
        ),
      ),
      child: Container(
        constraints: BoxConstraints(
          minHeight: compact ? 44 : 50,
          minWidth: wide ? double.infinity : 64,
        ),
        padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 22, vertical: 8),
        child: Row(
          mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (glyph != null) ...[
              GlyphIcon(glyph!, size: 20, color: text),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: Type.strong.copyWith(color: text, height: 1.15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlabPainter extends CustomPainter {
  const _SlabPainter(this.face, this.side, this.depth, this.t, {required this.outline});
  final Color face;
  final Color side;
  final double depth;
  final double t;
  final bool outline;

  @override
  void paint(Canvas canvas, Size size) {
    const r = Radius.circular(14);
    final drop = t * (depth - 1);
    final base = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, depth, size.width, size.height - depth),
      r,
    );
    final top = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, drop, size.width, size.height - depth),
      r,
    );
    canvas
      ..drawRRect(base, Paint()..color = side)
      ..drawRRect(top, Paint()..color = face);
    if (outline) {
      canvas.drawRRect(
        top.deflate(.75),
        Paint()
          ..color = side
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(_SlabPainter old) =>
      old.t != t || old.face != face || old.side != side;
}

class LinkButton extends StatelessWidget {
  const LinkButton({
    super.key,
    required this.label,
    required this.onTap,
    this.color = biro,
    this.glyph,
  });
  final String label;
  final VoidCallback onTap;
  final Color color;
  final Glyph? glyph;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    label: label,
    radius: 8,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (glyph != null) ...[
            GlyphIcon(glyph!, size: 20, color: color),
            const SizedBox(width: 7),
          ],
          Flexible(
            child: Text(
              label,
              style: Type.strong.copyWith(
                fontSize: 15,
                color: color,
                decoration: TextDecoration.underline,
                decorationColor: color.withValues(alpha: .45),
                decorationThickness: 1.5,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class IconPress extends StatelessWidget {
  const IconPress({
    super.key,
    required this.glyph,
    required this.label,
    required this.onTap,
    this.color = ink,
  });
  final Glyph glyph;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    excludeFromSemantics: true,
    child: Press(
      onTap: onTap,
      label: label,
      radius: 22,
      child: SizedBox.square(
        dimension: 46,
        child: Center(child: GlyphIcon(glyph, color: color)),
      ),
    ),
  );
}

class Field extends StatelessWidget {
  const Field({
    super.key,
    required this.controller,
    this.focus,
    this.label,
    this.hint,
    this.help,
    this.error,
    this.semantic,
    this.keyboard,
    this.onChanged,
    this.onSubmit,
    this.autofocus = false,
    this.max = 60,
    this.lines = 1,
    this.align = TextAlign.left,
    this.style,
    this.formatters,
    this.capital = TextCapitalization.sentences,
  });

  final TextEditingController controller;
  final FocusNode? focus;
  final String? label;
  final String? hint;
  final String? help;
  final String? error;
  final String? semantic;
  final TextInputType? keyboard;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmit;
  final bool autofocus;
  final int max;
  final int lines;
  final TextAlign align;
  final TextStyle? style;
  final List<TextInputFormatter>? formatters;
  final TextCapitalization capital;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder line(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c, width: w),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: ExcludeSemantics(
              child: Text(label!, style: Type.strong.copyWith(fontSize: 15)),
            ),
          ),
        Semantics(
          label: semantic ?? label,
          textField: true,
          child: TextField(
            controller: controller,
            focusNode: focus,
            autofocus: autofocus,
            keyboardType: keyboard,
            textCapitalization: capital,
            textAlign: align,
            maxLines: lines,
            minLines: 1,
            onChanged: onChanged,
            onSubmitted: onSubmit,
            autofillHints: null,
            inputFormatters: [
              LengthLimitingTextInputFormatter(max),
              ...?formatters,
            ],
            style: style ?? Type.body,
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              hintText: hint,
              hintStyle: (style ?? Type.body).copyWith(
                color: const Color(0xFF6E749A),
                fontWeight: FontWeight.w400,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
              enabledBorder: line(error == null ? const Color(0xFF8A90B5) : oweRed, 1.5),
              focusedBorder: line(error == null ? biro : oweRed, 2.5),
              border: line(const Color(0xFF8A90B5), 1.5),
            ),
          ),
        ),
        if (error != null || help != null)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Semantics(
              liveRegion: error != null,
              child: Text(
                error ?? help!,
                style: Type.small.copyWith(
                  color: error != null ? oweRed : inkSoft,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Someone's round magnet.
class MateMagnet extends StatelessWidget {
  const MateMagnet(this.mate, {super.key, this.size = 34});
  final Flatmate mate;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(size, size + 3),
      painter: _MatePainter(mate.tint, mate.initial),
    ),
  );
}

class _MatePainter extends CustomPainter {
  const _MatePainter(this.tint, this.initial);
  final int tint;
  final String initial;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    paintButtonMagnet(
      canvas,
      Offset(r, r - 1),
      r - 1,
      plasticOf(tint),
      initial,
      shadow: false,
    );
  }

  @override
  bool shouldRepaint(_MatePainter old) =>
      old.tint != tint || old.initial != initial;
}

/// Pick one or several flatmates.
class MatePicker extends StatelessWidget {
  const MatePicker({
    super.key,
    required this.mates,
    required this.picked,
    required this.onTap,
    required this.me,
  });
  final List<Flatmate> mates;
  final Set<String> picked;
  final ValueChanged<String> onTap;
  final String me;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final m in mates)
        Builder(
          builder: (context) {
            final on = picked.contains(m.id);
            final name = m.id == me ? 'You' : m.name;
            return Press(
              onTap: () => onTap(m.id),
              selected: on,
              label: name,
              radius: 24,
              child: Container(
                constraints: const BoxConstraints(minHeight: 46, maxWidth: 190),
                padding: const EdgeInsets.fromLTRB(6, 5, 14, 5),
                decoration: BoxDecoration(
                  color: on ? Colors.white : Colors.white.withValues(alpha: .45),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: on ? ink : const Color(0xFFB9BED2),
                    width: on ? 2.2 : 1.4,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Opacity(opacity: on ? 1 : .55, child: MateMagnet(m, size: 31)),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        name,
                        overflow: TextOverflow.ellipsis,
                        style: Type.strong.copyWith(
                          fontSize: 15,
                          color: on ? ink : inkSoft,
                        ),
                      ),
                    ),
                    if (on) ...[
                      const SizedBox(width: 6),
                      const GlyphIcon(Glyph.check, size: 16),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
    ],
  );
}

/// One of a few, all visible at once.
class Segments<T> extends StatelessWidget {
  const Segments({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: ink.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        for (final e in options.entries)
          Expanded(
            child: Press(
              onTap: () => onChanged(e.key),
              selected: e.key == value,
              label: e.value,
              radius: 11,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                constraints: const BoxConstraints(minHeight: 44),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                decoration: BoxDecoration(
                  color: e.key == value ? Colors.white : Colors.white.withValues(alpha: 0),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: e.key == value ? ink : ink.withValues(alpha: 0),
                    width: 2,
                  ),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    e.value,
                    maxLines: 1,
                    style: Type.strong.copyWith(fontSize: 15, height: 1.1),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// White sheet with hairlines between rows. The list screens are made of it.
class Sheet extends StatelessWidget {
  const Sheet({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ruled = OnPaper.of(context) != null;
    return Container(
      decoration: ruled
          ? ledger
          : BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      clipBehavior: ruled ? Clip.none : Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, c) in children.indexed) ...[
            if (i > 0)
              Divider(height: 1, thickness: 1, indent: ruled ? 0 : 14, color: ruleBlue),
            c,
          ],
        ],
      ),
    );
  }
}

/// The lines in an exercise book: a firm one above and below, faint between.
const Color ruleBlue = Color(0xFFD3DBEE);
const BoxDecoration ledger = BoxDecoration(
  border: Border.symmetric(horizontal: BorderSide(color: Color(0xFF8D97C4), width: 1.4)),
);

/// Text is set so large that names and amounts no longer fit side by side.
bool bigText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 21;

/// A name with its figure beside it, or under it when there is no room.
class NameAndFigure extends StatelessWidget {
  const NameAndFigure({
    super.key,
    required this.name,
    required this.figure,
    this.stack = false,
  });

  /// Put the figure underneath whatever the text size.
  final bool stack;
  final Widget name;
  final Widget figure;

  @override
  Widget build(BuildContext context) => stack || bigText(context)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [name, const SizedBox(height: 4), figure],
        )
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: name),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: figure,
            ),
          ],
        );
}

void say(BuildContext context, String message, {String? action, VoidCallback? onAction}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  final wide = MediaQuery.sizeOf(context).width;
  m
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(message, style: Type.strong.copyWith(color: Colors.white, fontSize: 15)),
        backgroundColor: ink,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        width: wide > 620 && wide < 900 ? 480 : null,
        margin: wide <= 620
            ? const EdgeInsets.fromLTRB(12, 0, 12, 12)
            : wide < 900
            ? null
            // In the kitchen it lies on the drawers, clear of the fridge.
            : EdgeInsets.only(
                left: wide * .43,
                right: math.max(16, wide * .57 - 460),
                bottom: 14,
              ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        duration: Duration(seconds: action == null ? 3 : 6),
        persist: false,
        action: action == null
            ? null
            : SnackBarAction(
                label: action,
                textColor: const Color(0xFFFFE08A),
                onPressed: onAction ?? () {},
              ),
      ),
    );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String yes,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x8C1F2766),
      builder: (context) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Type.heading),
                const SizedBox(height: 8),
                Text(body, style: Type.body),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    PressButton(
                      label: yes,
                      danger: true,
                      compact: true,
                      onTap: () => Navigator.pop(context, true),
                    ),
                    PressButton(
                      label: 'Keep it',
                      quiet: true,
                      compact: true,
                      onTap: () => Navigator.pop(context, false),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ) ??
    false;

/// A ticked or empty box.
class CheckMark extends StatelessWidget {
  const CheckMark({super.key, required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    decoration: BoxDecoration(
      color: on ? ink : Colors.white,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: on ? ink : const Color(0xFF8A90B5), width: 2),
    ),
    child: on
        ? const Center(child: GlyphIcon(Glyph.check, size: 18, color: Colors.white))
        : null,
  );
}
