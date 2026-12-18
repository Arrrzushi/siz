import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siz/app.dart';
import 'package:siz/data/local_repository.dart';
import 'package:siz/data/sample_flat.dart';
import 'package:siz/platform/home_widget.dart';
import 'package:siz/state/flat_store.dart';

Future<void> _fonts() async {
  for (final (family, files) in const [
    ('Bagel', ['BagelFatOne']),
    ('VT323', ['VT323-Regular']),
    ('Kalam', ['Kalam-Regular']),
    ('Anek', ['AnekLatin-400', 'AnekLatin-500', 'AnekLatin-600', 'AnekLatin-700']),
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(
        Future.value(
          ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync()),
        ),
      );
    }
    await loader.load();
  }
}

void main() {
  final now = DateTime(2026, 12, 18, 20);
  late FlatStore store;

  setUpAll(_fonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double text = 1,
    bool sample = true,
    bool still = true,
  }) async {
    tester.view
      ..physicalSize = size * 2
      ..devicePixelRatio = 2;
    tester.platformDispatcher
      ..textScaleFactorTestValue = text
      ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: still,
      );
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    store = FlatStore(
      home: LocalRepository(),
      sampleRepository: () => LocalRepository(slot: 'sample'),
      clock: () => now,
    );
    if (sample) await store.openSample(sampleFlat(now), me: sampleMe);
    await tester.pumpWidget(SizApp(store: store));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> go(WidgetTester tester, String tab) async {
    await tester.tap(find.bySemanticsLabel(tab).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('set up a flat from nothing', (tester) async {
    await open(tester, sample: false);
    await tester.tap(find.text('Set up our fridge'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(EditableText).first, 'Monkey House');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('Next, the people'));
    await tester.tap(find.text('Next, the people'));
    await tester.pump(const Duration(milliseconds: 500));

    // Your own name is the one thing that cannot be skipped.
    await tester.ensureVisible(find.text('Plug it in'));
    await tester.tap(find.text('Plug it in'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Put yourself first.'), findsOneWidget);

    await tester.enterText(find.byType(EditableText).at(0), 'Aanya');
    await tester.enterText(find.byType(EditableText).at(2), 'Kabir');
    await tester.ensureVisible(find.text('Plug it in'));
    await tester.tap(find.text('Plug it in'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(store.flat.name, 'Monkey House');
    expect([for (final m in store.flat.mates) m.name], ['Aanya', 'Kabir']);
    expect(find.text('Settle up'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the first screen moves, then comes to rest', (tester) async {
    await open(tester, sample: false, still: false);
    for (var i = 0; i < 240; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Set up our fridge'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('add a bill and see it in the list', (tester) async {
    await open(tester);
    await go(tester, 'Add something');
    await tester.tap(find.text('A bill'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(EditableText).at(0), '1000');
    await tester.enterText(find.byType(EditableText).at(1), 'Gas cylinder');
    await tester.pump();
    await tester.tap(find.text('Put it on the fridge'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final bill = store.data.bills.firstWhere((b) => b.title == 'Gas cylinder');
    expect(bill.amount, 100000);
    expect(bill.shares.values.reduce((a, b) => a + b), 100000);
    await go(tester, 'List');
    expect(find.textContaining('Gas cylinder'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('tear a stub off, then stick it back on', (tester) async {
    await open(tester);
    final open0 = store.data.bills.firstWhere((b) => b.title == 'Blinkit').open;
    expect(open0.containsKey(sampleMe), isTrue);
    await go(tester, 'List');
    await tester.tap(find.text('Blinkit'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.ensureVisible(find.text('Mark as paid'));
    await tester.tap(find.text('Mark as paid'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    Map<String, int> now() =>
        store.data.bills.firstWhere((b) => b.title == 'Blinkit').open;
    expect(now().containsKey(sampleMe), isFalse);
    await tester.tap(find.text('Stick the stub back on'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(now(), open0);
    expect(find.text('Mark as paid'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('a copy without a server says so when you try to join', (tester) async {
    await open(tester, sample: false);
    await tester.ensureVisible(find.text('Join with a code'));
    await tester.tap(find.text('Join with a code'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(EditableText).last, 'K7RT');
    await tester.tap(find.text('Find the fridge'));
    await tester.pump();
    expect(find.textContaining('8 letters and numbers'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).last, 'k7rt 4mwx');
    await tester.tap(find.text('Find the fridge'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('this device'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  for (final (name, size, text) in const [
    ('a small phone', Size(360, 740), 1.0),
    ('very large text', Size(360, 740), 2.0),
    ('a laptop', Size(1440, 900), 1.0),
  ]) {
    testWidgets('every page fits on $name', (tester) async {
      await open(tester, size: size, text: text);
      expect(tester.takeException(), isNull);
      for (final tab in const ['List', 'Settle up', 'Flat']) {
        await go(tester, tab);
        expect(tester.takeException(), isNull, reason: tab);
      }
      await go(tester, 'Add something');
      expect(tester.takeException(), isNull, reason: 'add');
      await tester.tap(find.text('A bill'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: 'bill');
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('the Android widget gets what it needs', (tester) async {
    await open(tester);
    final text = jsonEncode(HomeWidget.snapshot(store));
    final j = jsonDecode(text) as Map<String, dynamic>;
    expect(j['flat'], 'Shanti');
    expect(j['chores'], isNotEmpty);
    final chore = (j['chores'] as List).first as Map<String, dynamic>;
    expect(DateTime.tryParse(chore['due'] as String), isNotNull);
    expect(chore['art'], isNotEmpty);
    expect(j['base'], matches(RegExp(r'^#[0-9a-f]{8}$')));
    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
