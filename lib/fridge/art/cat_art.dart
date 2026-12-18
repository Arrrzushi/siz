import 'package:flutter/widgets.dart';

import 'vector_art.dart';

const _fur = Color(0xFFFFFFFF);
const _line = Color(0xFF2E2F8F);
const _dark = Color(0xFF4143A8);

/// The SIZ cat with the boba, redrawn from the original logo on a 500 grid.
/// [tea] tints the drink.
void paintCat(Canvas canvas, double size, {Color tea = const Color(0xFFF2C9A0)}) {
  canvas.save();
  // The drawing occupies x 68..424, y 112..460 of the original artwork.
  final s = size / 372;
  canvas.scale(s);
  canvas.translate(-60, -100);

  final line = Paint()
    ..color = _line
    ..style = PaintingStyle.stroke
    ..strokeWidth = 8
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  void fill(String d, Color c) =>
      canvas.drawPath(svgPath(d), Paint()..color = c);
  void draw(String d, [double w = 8]) =>
      canvas.drawPath(svgPath(d), line..strokeWidth = w);

  // One closed silhouette: tail, back, belly and head.
  const body =
      'M113 250C108 226 120 218 136 208C160 192 166 168 146 166'
      'C116 163 84 196 77 244C69 300 74 340 96 376C126 426 180 454 246 454'
      'C322 454 386 410 410 346C420 318 421 262 417 214C415 190 411 178 404 178'
      'C395 178 384 192 377 204C364 196 350 191 336 189C332 174 323 157 313 157'
      'C303 157 295 174 290 191C272 202 265 222 266 244L240 268L224 292L188 322L172 378L188 398C132 358 108 304 113 250Z';
  fill(body, _fur);
  fill(
    'M113 250C108 226 120 218 136 208C160 192 166 168 146 166'
    'C116 163 84 196 78 240C90 243 102 246 113 250Z',
    _dark,
  );
  draw(body.substring(0, body.indexOf('L240')));
  draw('M113 250C108 304 132 358 188 398');
  fill('M168 378Q186 380 190 400Q174 394 168 378Z', _dark);

  // The cup, tilted towards the cat.
  fill('M190 166L264 189L239 268Q236 277 227 274L182 259Q172 255 174 245Z', _fur);
  fill('M181 214Q194 206 208 213Q224 221 238 214Q248 210 256 216L239 268Q236 277 227 274L182 259Q172 255 174 245Z', tea);
  for (final (x, y) in const [
    (190.0, 228.0), (208.0, 232.0), (226.0, 239.0),
    (185.0, 245.0), (203.0, 250.0), (221.0, 255.0),
  ]) {
    canvas.drawCircle(Offset(x, y), 6.4, Paint()..color = _dark);
  }
  draw('M190 166L264 189L239 268Q236 277 227 274L182 259Q172 255 174 245Z');
  fill('M188 164L267 189L262 206L184 181Z', _dark);
  fill('M216 140Q223 137 230 142L227 205L214 202Z', _dark);
  draw('M188 164L267 189L262 206L184 181Z', 6);
  draw('M239 250L268 276M206 270L222 290M196 302Q210 290 224 292', 8);

  // Back paws.
  const left = 'M172 378C146 352 132 310 138 284C144 262 170 260 181 280C190 298 184 310 190 322';
  fill('$left L200 380Z', _fur);
  draw(left);
  _paw(canvas, const Offset(157, 312), -0.1);
  const right = 'M224 406C196 386 214 342 240 318C258 302 282 300 294 314C306 330 294 346 281 358L270 372';
  fill('$right L250 400Z', _fur);
  draw(right);
  _paw(canvas, const Offset(264, 344), 0.55);
  draw('M304 330Q320 338 324 354');

  // The arm tucked under the chin.
  const arm = 'M412 312C402 286 378 282 356 292C336 301 330 314 334 326C338 338 352 342 366 338';
  fill('${arm}L408 340Z', _fur);
  draw(arm);
  draw('M344 322L350 330M358 318L362 327', 6);

  // Face.
  fill('M331 191Q352 187 373 199Q370 226 351 237Q334 234 328 214Z', _dark);
  fill('M304 190Q305 178 313 172Q321 180 324 192Q313 188 304 190Z', _dark);
  fill('M383 206Q391 198 399 194Q406 202 406 214Q394 206 383 206Z', _dark);
  for (final (x, y, dx) in const [(303.0, 245.0, 6.0), (374.0, 259.0, -2.0)]) {
    canvas.drawCircle(Offset(x, y), 19, Paint()..color = _fur);
    canvas.drawCircle(Offset(x + dx, y + 1), 13.5, Paint()..color = _dark);
    canvas.drawCircle(Offset(x + dx + 5, y - 4), 4, Paint()..color = _fur);
    canvas.drawCircle(Offset(x, y), 19, line..strokeWidth = 7);
  }
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(330, 267), width: 12, height: 9),
    Paint()..color = _dark,
  );
  draw('M306 276Q315 291 328 280Q337 293 351 285', 6);
  _star(canvas, const Offset(180, 129), 15);
  _star(canvas, const Offset(266, 142), 12);
  canvas.restore();
}

void _paw(Canvas canvas, Offset c, double turn) {
  final p = Paint()..color = _dark;
  canvas
    ..save()
    ..translate(c.dx, c.dy)
    ..rotate(turn);
  canvas.drawOval(
    Rect.fromCenter(center: Offset.zero, width: 22, height: 26),
    p,
  );
  for (final (x, y) in const [(-13.0, -19.0), (0.0, -26.0), (13.0, -19.0)]) {
    canvas.drawCircle(Offset(x, y), 5.6, p);
  }
  canvas.restore();
}

void _star(Canvas canvas, Offset c, double r) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final o = c + Offset.fromDirection(-1.45 + i * 0.6283, i.isEven ? r : r * .46);
    i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
  }
  path.close();
  canvas.drawPath(path, Paint()..color = _dark);
  canvas.drawPath(
    path,
    Paint()
      ..color = _dark
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .3
      ..strokeJoin = StrokeJoin.round,
  );
}

/// The cat on its pink disc: the app's magnet, icon and loading picture.
class CatDisc extends StatelessWidget {
  const CatDisc({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'The SIZ cat, curled up with a boba tea',
    image: true,
    child: CustomPaint(size: Size.square(size), painter: const CatDiscPainter()),
  );
}

const Color catPink = Color(0xFFF9CFD3);

class CatDiscPainter extends CustomPainter {
  const CatDiscPainter({this.disc = true});
  final bool disc;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    if (disc) {
      canvas.drawCircle(Offset(s / 2, s / 2), s / 2, Paint()..color = catPink);
    }
    canvas.save();
    canvas.translate(s * .145, s * .115);
    paintCat(canvas, s * .72);
    canvas.restore();
  }

  @override
  bool shouldRepaint(CatDiscPainter old) => old.disc != disc;
}

