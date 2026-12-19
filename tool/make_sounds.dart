// Makes every sound in the app from arithmetic, so there is nothing to
// license and nothing recorded. Run from the project root:
//   dart run tool/make_sounds.dart
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const rate = 22050;
final _r = Random(5);

typedef Wave = double Function(double t);

double _noise() => _r.nextDouble() * 2 - 1;

/// A struck thing: a few tones that each die away at their own pace.
Wave modes(List<(double hz, double level, double decay)> of) =>
    (t) => of.fold(0, (a, m) => a + sin(2 * pi * m.$1 * t) * m.$2 * exp(-t * m.$3));

Float64List render(double seconds, Wave w) => Float64List.fromList([
  for (var i = 0; i < (seconds * rate).round(); i++) w(i / rate),
]);

/// Two one-pole filters back to back leave the band between [low] and [high].
Float64List band(Float64List x, double low, double high) {
  final a = 1 - exp(-2 * pi * high / rate), b = 1 - exp(-2 * pi * low / rate);
  var l = 0.0, h = 0.0;
  return Float64List.fromList([
    for (final v in x) (l += a * (v - l)) - (h += b * (l - h)),
  ]);
}

Float64List mix(List<Float64List> parts) {
  final out = Float64List(parts.fold(0, (n, p) => max(n, p.length)));
  for (final p in parts) {
    for (var i = 0; i < p.length; i++) {
      out[i] += p[i];
    }
  }
  return out;
}

Float64List late_(double seconds, Float64List x) =>
    Float64List.fromList([...Float64List((seconds * rate).round()), ...x]);

void save(String name, Float64List x, double peak) {
  final top = x.fold(0.0, (a, v) => max(a, v.abs()));
  final bytes = BytesBuilder();
  final data = ByteData(x.length * 2);
  for (var i = 0; i < x.length; i++) {
    // The last few milliseconds fade, so nothing ends on a click.
    final end = min(1.0, (x.length - i) / (rate * .006));
    data.setInt16(i * 2, (x[i] / top * peak * end * 32767).round(), Endian.little);
  }
  final head = ByteData(44);
  void text(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      head.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  head.setUint32(4, 36 + data.lengthInBytes, Endian.little);
  text(8, 'WAVEfmt ');
  head
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  text(36, 'data');
  head.setUint32(40, data.lengthInBytes, Endian.little);
  bytes
    ..add(head.buffer.asUint8List())
    ..add(data.buffer.asUint8List());
  File('assets/sounds/$name.wav').writeAsBytesSync(bytes.takeBytes());
  final loud = sqrt(x.fold(0.0, (a, v) => a + v * v) / x.length) / top * peak;
  stdout.writeln('$name  ${(x.length / rate * 1000).round()} ms  '
      'peak $peak  rms ${loud.toStringAsFixed(3)}  ${data.lengthInBytes + 44} bytes');
}

void main() {
  Directory('assets/sounds').createSync(recursive: true);

  // A magnet meeting a steel door: a tap, a short ring, a hollow thud.
  save(
    'clack',
    mix([
      render(.15, modes([(172, .9, 46), (318, .5, 60), (1460, .34, 95), (2610, .24, 130), (3920, .13, 170)])),
      band(render(.02, (t) => _noise() * exp(-t * 420) * 1.6), 900, 7000),
    ]),
    .5,
  );

  // One perforation letting go.
  save(
    'hole',
    band(render(.028, (t) => _noise() * exp(-t * 230)), 1500, 6500),
    .22,
  );

  // The rest of them at once: grains of torn fibre, quicker and quicker.
  final grains = <Float64List>[];
  var at = 0.0;
  while (at < .3) {
    final level = .35 + at * 1.8 + _r.nextDouble() * .3;
    grains.add(late_(at, render(.02, (t) => _noise() * exp(-t * 260) * level)));
    at += .011 - at * .024 + _r.nextDouble() * .003;
  }
  save(
    'rip',
    band(
      mix([...grains, render(.34, (t) => _noise() * .16 * sin(pi * min(1, t / .34)))]),
      1100,
      7200,
    ),
    .5,
  );

  // The rubber seal giving way, and a little air.
  save(
    'pop',
    mix([
      render(.2, (t) => sin(2 * pi * (120 * t - 150 * t * t)) * exp(-t * 24)),
      band(render(.16, (t) => _noise() * exp(-t * 34) * min(1, t * 160) * .55), 300, 1900),
    ]),
    .55,
  );

  // The door shut: a thud, then the bottles in the door remember it.
  save(
    'shut',
    mix([
      render(.42, modes([(74, 1, 17), (131, .5, 25), (212, .2, 40)])),
      band(render(.05, (t) => _noise() * exp(-t * 120) * .8), 200, 2400),
      for (final (d, hz, v) in [(.03, 2180.0, .1), (.052, 2890.0, .07), (.094, 2210.0, .05), (.15, 2870.0, .03)])
        late_(d, render(.2, modes([(hz, v, 30), (hz * 2.71, v * .4, 55)]))),
    ]),
    .6,
  );

  // One line from the till: the head buzzes across and the paper steps up.
  save(
    'line',
    band(
      render(.05, (t) {
        final buzz = sin(2 * pi * 415 * t) > 0 ? 1.0 : -1.0;
        return (buzz * .5 + _noise() * .4) * sin(pi * min(1, t / .05));
      }),
      500,
      4200,
    ),
    .2,
  );

  // The cutter at the end of the roll.
  save(
    'cut',
    mix([
      band(render(.09, (t) => _noise() * min(1, t * 60) * exp(-t * 26)), 1700, 7600),
      late_(.075, render(.06, modes([(820, .5, 90), (1930, .4, 120), (3350, .2, 160)]))),
    ]),
    .42,
  );

  // Paper picked up.
  save(
    'paper',
    band(
      render(.14, (t) => _noise() * pow(sin(pi * t / .14), 2) * (.6 + .4 * sin(2 * pi * 31 * t))),
      1500,
      5200,
    ),
    .16,
  );

  // A rubber stamp.
  save(
    'stamp',
    mix([
      render(.13, modes([(96, 1, 38), (205, .4, 60)])),
      band(render(.03, (t) => _noise() * exp(-t * 170) * .7), 300, 2600),
    ]),
    .55,
  );
}
