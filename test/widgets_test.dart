import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siz/app.dart';
import 'package:siz/data/local_repository.dart';
import 'package:siz/data/sample_flat.dart';
import 'package:siz/engine/split.dart';
import 'package:siz/fridge/door_world.dart';
import 'package:siz/models/models.dart';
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
    if (sample) {
      await store.openSample(sampleFlat(now), me: sampleMe, prints: samplePrints());
    }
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

  testWidgets('one line makes a bill, and undo takes it back', (tester) async {
    await open(tester);
    final before = store.data.bills.length;
    await go(tester, 'Add a bill or something else');
    await tester.enterText(find.byType(EditableText).first, 'Momos 600 with Kabir');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Print it'));
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    final bill = store.data.bills.firstWhere((b) => b.title == 'Momos');
    expect(bill.shares, {'aanya': 30000, 'kabir': 30000});
    await tester.tap(find.text('Undo'));
    await tester.pump(const Duration(seconds: 1));
    expect(store.data.bills.length, before);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('closing the till while it prints does not lose the bill', (tester) async {
    await open(tester, still: false);
    await go(tester, 'Add a bill or something else');
    await tester.enterText(find.byType(EditableText).first, 'Chai 80');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Print it'));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.bySemanticsLabel('Put the till away').last);
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    expect(store.data.bills.where((b) => b.title == 'Chai').length, 1);
    expect(find.text('Settle up'), findsWidgets, reason: 'still at home');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('filling in a slip takes it off the door', (tester) async {
    await open(tester);
    final r = store.data.repeats.firstWhere((r) => r.title == 'Electricity');
    await store.saveRepeat(r.copyWith(next: now));
    await tester.pump(const Duration(milliseconds: 300));
    expect(store.slips.single.id, r.id);
    await go(tester, 'List');
    await tester.tap(find.text('Electricity').first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Fill in the amount'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Skip it'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).last, 'Electricity 2950');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Print it'));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    expect(store.slips, isEmpty);
    expect(
      [for (final b in store.data.bills) if (b.repeatOf == r.id) b.amount],
      contains(295000),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('the long way round to a bill', (tester) async {
    await open(tester);
    await go(tester, 'Add a bill or something else');
    await tester.tap(find.text('Details'));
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
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('ticking the last thing off the list offers the bill', (tester) async {
    await open(tester);
    await go(tester, 'List');
    await tester.tap(find.text('Shopping'));
    await tester.pump(const Duration(milliseconds: 500));
    for (final i in store.data.shopping.where((i) => !i.bought).toList()) {
      await tester.ensureVisible(find.text(i.name));
      await tester.pump();
      await tester.tap(find.text(i.name));
      await tester.pump(const Duration(milliseconds: 400));
    }
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.text('That is the whole list.'), findsOneWidget);
    await tester.tap(find.text('Make the bill').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Print it'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  for (final hour in [0, 5, 20]) {
    testWidgets('a bill just put up is on the door at $hour:05', (tester) async {
      final now = DateTime(2026, 12, 18, hour, 5);
      final world = DoorWorld();
      addTearDown(world.dispose);
      final base = sampleFlat(now);
      expect(base.bills.where((b) => b.createdAt.isAfter(now)), isEmpty);
      expect(base.payments.where((p) => p.at.isAfter(now)), isEmpty);
      // Dated last week, so it is far down the list, but printed this minute.
      final fresh = Bill(
        id: 'fresh',
        title: 'Pizza',
        amount: 84000,
        paidBy: 'rohan',
        on: now.subtract(const Duration(days: 7)),
        mode: SplitMode.equal,
        values: const {},
        shares: {for (final m in base.flat.mates) m.id: 21000},
        createdAt: now,
      );
      world
        ..still = true
        ..resize(const Size(470, 800), 2, 1)
        ..sync(
          FlatData(flat: base.flat, bills: [fresh, ...base.bills], pins: base.pins, chores: base.chores),
          me: sampleMe,
          now: now,
        );
      expect(world['bill_fresh'], isNotNull);
    });
  }

  testWidgets('long chore names do not lie on each other on a small phone', (tester) async {
    final world = DoorWorld();
    addTearDown(world.dispose);
    final base = sampleFlat(now);
    const names = [
      'Scrub the whole bathroom floor',
      'Take the dustbins downstairs',
      'Wash up the big kadhai',
      'Water the balcony plants',
      'Descale the electric kettle',
      'Wipe the kitchen counters',
    ];
    final data = FlatData(
      flat: base.flat,
      bills: base.bills,
      chores: [
        for (final (i, n) in names.indexed)
          Chore(
            id: 'c$i',
            name: n,
            art: 'mop',
            points: 2,
            everyDays: 7,
            rota: [for (final m in base.flat.mates) m.id],
            turn: 'meera',
            due: now,
          ),
      ],
    );
    world
      ..still = true
      ..resize(const Size(348, 560), 2, 1)
      ..sync(data, me: sampleMe, now: now);
    final rects = [
      for (final i in world.painted)
        if (i.kind == DoorKind.chore) world.restRect(i).deflate(3),
    ];
    expect(rects.length, names.length);
    for (final (n, a) in rects.indexed) {
      for (final b in rects.skip(n + 1)) {
        expect(a.overlaps(b), isFalse, reason: '$a lies on $b');
      }
    }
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
      final wide = size.width >= 900;
      for (final tab in [
        if (wide) ...['Bills', 'Chores', 'Shopping', 'Dress up'] else 'List',
        'Settle up',
        'Flat',
      ]) {
        await go(tester, tab);
        expect(tester.takeException(), isNull, reason: tab);
      }
      if (!wide) {
        await go(tester, 'Add a bill or something else');
        expect(tester.takeException(), isNull, reason: 'till');
      }
      await tester.tap(find.text('Details'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: 'bill');
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('going from a laptop to a phone and back', (tester) async {
    await open(tester, size: const Size(1440, 900));
    for (final size in const [Size(390, 844), Size(1440, 900), Size(390, 450)]) {
      tester.view.physicalSize = size * 2;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull, reason: '$size');
    }
    await tester.pumpWidget(const SizedBox());
  });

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
