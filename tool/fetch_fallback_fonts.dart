// Copies the fonts the web version may need for other scripts into
// web/fallback, so a name in Tamil or an emoji in a note never sends a request
// to Google. The engine asks for exact file names that change between Flutter
// releases, so run this again after upgrading Flutter:
//
//   dart run tool/fetch_fallback_fonts.dart          downloads what is missing
//   dart run tool/fetch_fallback_fonts.dart --check  only says what is missing
//
// Nothing here is loaded until somebody types a letter that needs it.
// ignore_for_file: avoid_print
import 'dart:io';

const _wanted = [
  'Noto Sans', // Greek, Cyrillic, Vietnamese
  'Noto Sans Arabic',
  'Noto Sans Bengali',
  'Noto Sans Devanagari',
  'Noto Sans Gujarati',
  'Noto Sans Gurmukhi',
  'Noto Sans Hebrew',
  'Noto Sans Kannada',
  'Noto Sans Malayalam',
  'Noto Sans Math',
  'Noto Sans Meetei Mayek',
  'Noto Sans Ol Chiki',
  'Noto Sans Oriya',
  'Noto Sans Sinhala',
  'Noto Sans Symbols',
  'Noto Sans Tamil',
  'Noto Sans Telugu',
  'Noto Sans Thai',
];

Future<void> main(List<String> args) async {
  final flutter = File(
    Process.runSync('which', ['flutter']).stdout.toString().trim(),
  ).resolveSymbolicLinksSync();
  final root = File(flutter).parent.parent.path;
  final list = File(
    '$root/bin/cache/flutter_web_sdk/lib/_engine/engine/font_fallback_data.dart',
  );
  if (!list.existsSync()) {
    print('Build for the web once first, so Flutter fetches its web engine.');
    exitCode = 1;
    return;
  }
  final found = RegExp(r"NotoFont\(\s*'([^']+)',\s*'([^']+)'")
      .allMatches(list.readAsStringSync())
      .where((m) => _wanted.contains(m[1]) || m[1]!.startsWith('Noto Color Emoji'));
  final http = HttpClient();
  final keep = <String>{};
  for (final m in found) {
    final file = File('web/fallback/${m[2]}');
    keep.add(file.path);
    if (file.existsSync()) continue;
    if (args.contains('--check')) {
      print('Missing ${m[1]}');
      exitCode = 1;
      continue;
    }
    final request = await http.getUrl(
      Uri.parse('https://fonts.gstatic.com/s/${m[2]}'),
    );
    final response = await request.close();
    if (response.statusCode != 200) {
      print('${m[1]} answered ${response.statusCode}');
      exitCode = 1;
      continue;
    }
    file.createSync(recursive: true);
    await response.pipe(file.openWrite());
    print('${m[1]}: ${file.lengthSync() ~/ 1024} KB');
  }
  http.close();
  if (args.contains('--check')) return;
  // Old releases' files go, the licence stays.
  for (final f in Directory('web/fallback').listSync(recursive: true).whereType<File>()) {
    if (!keep.contains(f.path) && !f.path.endsWith('.txt')) f.deleteSync();
  }
}
