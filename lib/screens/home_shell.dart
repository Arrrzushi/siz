import 'dart:async';

import 'package:flutter/material.dart';

import '../data/flat_repository.dart';
import '../door/note_editor.dart';
import '../fridge/art/glyphs.dart';
import '../fridge/fridge_view.dart';
import '../fridge/receipt_view.dart';
import '../kitchen/kitchen.dart';
import '../kitchen/wall.dart';
import '../models/models.dart';
import '../platform/home_widget.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../till/composer.dart';
import '../till/month_view.dart';
import '../widgets/controls.dart';
import 'bill_page.dart';
import 'chore_page.dart';
import 'dress_tab.dart';
import 'flat_tab.dart';
import 'list_tab.dart';
import 'page.dart';
import 'repeat_sheet.dart';
import 'settle_tab.dart';

enum HomeTab { fridge, list, settle, flat, dress }

/// The fridge, the kick plate under it, and the pages it leads to. With room
/// to spare it is a whole kitchen: the fridge stands at one end, the pages are
/// taped to the tiles, and the till sits on the worktop.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.store});
  final FlatStore store;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  HomeTab _tab = HomeTab.fridge;
  final _fridge = FridgeController();
  ListPart _part = ListPart.bills;
  bool _wide = false;

  /// What the till on the worktop has been handed.
  TillStart _start = const TillStart();

  FlatStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store.addListener(_changed);
    HomeWidget.onOpen = (where) {
      if (mounted && where == 'settle') _go(HomeTab.settle);
    };
    _changed();
    unawaited(
      HomeWidget.openedFrom().then((where) {
        if (mounted && where == 'settle') _go(HomeTab.settle);
      }),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.removeListener(_changed);
    HomeWidget.onOpen = null;
    _fridge.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _store.wake();
  }

  String? _told;

  /// How many things were still to buy when we last looked.
  int _toBuy = 0;

  /// Ticking off the last thing on the list is the moment the bill is in hand.
  void _watchList() {
    final list = _store.data.shopping;
    final left = list.where((i) => !i.bought).length;
    final done = left == 0 && _toBuy > 0 && list.any((i) => i.boughtBy == _store.me);
    _toBuy = left;
    if (!done) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      say(
        context,
        'That is the whole list.',
        action: 'Make the bill',
        onAction: _billFromShopping,
      );
    });
  }

  void _changed() {
    if (!_store.hasFlat) {
      if (_store.state is FridgeEmpty) unawaited(HomeWidget.clear());
      return;
    }
    _watchList();
    if (!_store.isSample) unawaited(HomeWidget.push(_store));
    final problem = _store.problem;
    if (problem != null && problem != _told) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) say(context, problem);
      });
    }
    _told = problem;
  }

  void _go(HomeTab tab) {
    if (tab == HomeTab.fridge || tab == HomeTab.dress) _fridge.open = false;
    _fridge.landing = tab == HomeTab.dress && !_wide && _stage.height > 0
        ? ((_stage.height - MagnetTin.height) / _stage.height).clamp(.3, 1)
        : 1;
    setState(() => _tab = tab);
  }

  void _openList(ListPart part) => setState(() {
    _fridge.landing = 1;
    _part = part;
    _tab = HomeTab.list;
  });

  // Bills --------------------------------------------------------------------

  void _printed(Bill bill, Undo undo) {
    if (!mounted) return;
    _fridge.open = false;
    if (!_wide) setState(() => _tab = HomeTab.fridge);
    say(
      context,
      '${bill.title} is on the fridge.',
      action: 'Undo',
      onAction: () => unawaited(undo()),
    );
  }

  /// Hands the till something to print. On a laptop it is always out; on a
  /// phone it comes up from below.
  Future<void> _till([TillStart start = const TillStart()]) async {
    if (_wide && KitchenPlan(_stage).hasTill) {
      setState(() => _start = start);
      return;
    }
    await Navigator.of(context).push(
      TillRoute(
        store: _store,
        start: start,
        onPrinted: _printed,
        onDetails: _fullBill,
        onSkip: start.repeat == null ? null : () => _skip(start.repeat!),
        onOther: _other,
      ),
    );
  }

  Future<void> _skip(Repeat r) async {
    final undo = await _store.skipRound(r);
    if (!mounted) return;
    setState(() => _start = const TillStart());
    say(
      context,
      'No ${r.title} this time.',
      action: 'Undo',
      onAction: () => unawaited(undo()),
    );
  }

  Future<void> _fullBill(TillDraft draft) async {
    final saved = await openPage<Bill>(
      context,
      (_) => BillPage(store: _store, draft: draft),
    );
    if (saved == null || !mounted) return;
    setState(() => _start = const TillStart());
    _fridge.open = false;
    say(context, '${saved.title} is on the fridge.');
  }

  Future<void> _editBill(Bill bill) async {
    final saved = await openPage<Bill>(
      context,
      (_) => BillPage(store: _store, bill: bill),
    );
    if (saved != null && mounted) say(context, '${saved.title} is changed.');
  }

  void _billFromShopping() {
    final bought = _store.data.shopping.where((i) => i.bought).toList();
    unawaited(_till(TillStart(line: 'Groceries ', bought: bought)));
  }

  void _fillSlip(Repeat r) => unawaited(_till(TillStart(repeat: r)));

  void _showBill(Bill bill) =>
      unawaited(showReceipt(context, _store, bill, onEdit: _editBill));

  void _printMonth(DateTime month) => unawaited(
    showMonth(context, _store, month, onSettle: () => _go(HomeTab.settle)),
  );

  Future<void> _addChore([Chore? edit]) async {
    await openPage<bool>(context, (_) => ChorePage(store: _store, chore: edit));
  }

  void _other(TillOther pick) {
    switch (pick) {
      case TillOther.chore:
        unawaited(_addChore());
      case TillOther.shopping:
        if (_wide) {
          _openList(ListPart.shopping);
        } else {
          setState(() => _tab = HomeTab.fridge);
          _fridge.open = true;
        }
      case TillOther.note:
        if (!_wide) setState(() => _tab = HomeTab.fridge);
        unawaited(writeNote(context, _store));
      case TillOther.dress:
        _go(HomeTab.dress);
    }
  }

  // Building -----------------------------------------------------------------

  Size _stage = Size.zero;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    _wide = width >= 900;
    return Scaffold(
      resizeToAvoidBottomInset: !_wide,
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          if (!_store.hasFlat) return const SizedBox();
          return Column(
            children: [
              _banner(),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: _hasBanner,
                  // Clipped, so the door swings behind the banner and not
                  // across it.
                  child: ClipRect(child: _wide ? _kitchen() : _narrow()),
                ),
              ),
            ],
          );
        },
      ),
      // In the scaffold's own slot, so messages sit above it, not on it.
      bottomNavigationBar: _wide
          ? null
          : ListenableBuilder(
              listenable: _store,
              builder: (context, _) => !_store.hasFlat
                  ? const SizedBox()
                  : KickPlate(
                      tab: _tab == HomeTab.dress ? HomeTab.fridge : _tab,
                      onTab: _go,
                      onAdd: _till,
                    ),
            ),
    );
  }

  Widget _banner() {
    final sample = _store.isSample;
    final offline = _store.offline;
    if (!sample && !offline) return const SizedBox();
    return ColoredBox(
      color: sample ? ink : const Color(0xFF7A3A00),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.only(left: 16, right: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  sample
                      ? 'Sample flat. These people are made up.'
                      : 'Offline. Changes will go out when you are back.',
                  style: Type.small.copyWith(color: Colors.white),
                ),
              ),
              if (sample)
                LinkButton(
                  label: 'Set up yours',
                  color: const Color(0xFFFFE08A),
                  onTap: () => unawaited(_store.closeSample()),
                )
              else
                const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  bool get _hasBanner => _store.isSample || _store.offline;

  Widget _door() => FridgeView(
    key: ValueKey(_store.flat.id),
    store: _store,
    controller: _fridge,
    onBill: _showBill,
    onNote: () => _go(HomeTab.settle),
    onClip: () => _openList(ListPart.bills),
    onShoppingBill: _billFromShopping,
    onSticky: (p) => unawaited(writeNote(context, _store, p)),
    onPhoto: (p) => unawaited(lookAtPhoto(context, _store, p)),
    onSlip: _fillSlip,
    onMonth: _printMonth,
  );

  Widget _page(HomeTab tab) => switch (tab) {
    HomeTab.list || HomeTab.fridge => ListTab(
      store: _store,
      part: _part,
      showParts: !_wide,
      onPart: (p) => setState(() => _part = p),
      onBill: _showBill,
      onChore: _addChore,
      onAddBill: _till,
      onAddChore: _addChore,
      onMonth: _printMonth,
      onRepeat: (r) =>
          unawaited(showRepeat(context, _store, r, onFill: _fillSlip)),
      onShoppingBill: _billFromShopping,
    ),
    HomeTab.settle => SettleTab(
      store: _store,
      onAddBill: _till,
      onMonth: _printMonth,
    ),
    HomeTab.flat => FlatTab(
      store: _store,
      onLeft: () => unawaited(_store.closeSample()),
      onDress: _wide ? null : () => _go(HomeTab.dress),
    ),
    HomeTab.dress => DressTab(store: _store),
  };

  Widget _narrow() {
    final enamel = Enamel.of(_store.flat.enamel);
    final onDoor = _tab == HomeTab.fridge || _tab == HomeTab.dress;
    return LayoutBuilder(
      builder: (context, box) {
        _stage = box.biggest;
        return Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: TilePainter(enamel)),
            // Kept alive, so nothing on the door jumps when you come back.
            Offstage(
              offstage: !onDoor,
              child: TickerMode(
                enabled: onDoor,
                child: SafeArea(
                  bottom: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 470),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
                        child: _door(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (!onDoor) OnPaper(fixed: false, child: _page(_tab)),
            if (_tab == HomeTab.dress)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 1, end: 0),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 280),
                  curve: const Cubic(.2, .9, .3, 1),
                  builder: (context, t, child) => FractionalTranslation(
                    translation: Offset(0, t),
                    child: child,
                  ),
                  child: MagnetTin(
                    store: _store,
                    onDone: () => _go(HomeTab.fridge),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _kitchen() {
    final enamel = Enamel.of(_store.flat.enamel);
    final tab = _tab == HomeTab.fridge ? HomeTab.list : _tab;
    RailItem part(ListPart p, Glyph glyph, String label) => RailItem(
      glyph,
      label,
      on: tab == HomeTab.list && _part == p,
      onTap: () => _openList(p),
    );
    return LayoutBuilder(
      builder: (context, box) {
        _stage = box.biggest;
        final plan = KitchenPlan(box.biggest);
        final foot = box.maxHeight - plan.counter;
        return Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: KitchenBack(enamel, plan)),
              ),
            ),
            Positioned.fromRect(
              rect: plan.page,
              child: OnPaper(
                fixed: true,
                child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder: (now, before) =>
                      Stack(fit: StackFit.expand, children: [?now, ...before]),
                  // The old sheet is pulled down behind the worktop and the
                  // next one is already there.
                  transitionBuilder: (child, a) => AnimatedBuilder(
                    animation: a,
                    child: child,
                    builder: (context, child) =>
                        a.status == AnimationStatus.reverse
                        ? FractionalTranslation(
                            translation: Offset(0, (1 - a.value) * 1.02),
                            child: child,
                          )
                        : child!,
                  ),
                  child: KeyedSubtree(
                    key: ValueKey((tab, tab == HomeTab.list ? _part : null)),
                    child: _page(tab),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: plan.counter,
              height: foot,
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: Worktop(enamel, plan.door.right + 18),
                  ),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: plan.rail,
              child: KitchenRail(
                towel: enamel.deep,
                items: [
                  part(ListPart.bills, Glyph.receipt, 'Bills'),
                  part(ListPart.chores, Glyph.check, 'Chores'),
                  part(ListPart.shopping, Glyph.bag, 'Shopping'),
                  for (final (t, glyph, label) in const [
                    (HomeTab.settle, Glyph.settle, 'Settle up'),
                    (HomeTab.flat, Glyph.flat, 'Flat'),
                    (HomeTab.dress, Glyph.sticker, 'Dress up'),
                  ])
                    RailItem(glyph, label, on: tab == t, onTap: () => _go(t)),
                  if (!plan.hasTill)
                    RailItem(
                      Glyph.plus,
                      'Add',
                      on: false,
                      loud: true,
                      onTap: _till,
                    ),
                ],
              ),
            ),
            if (plan.till case final till?)
              Positioned.fromRect(
                rect: till,
                child: Till(
                  store: _store,
                  start: _start,
                  onPrinted: (bill, undo) {
                    _printed(bill, undo);
                    if (mounted) setState(() => _start = const TillStart());
                  },
                  onDetails: _fullBill,
                  onMonth: _printMonth,
                  onSkip: _start.repeat == null
                      ? null
                      : () => _skip(_start.repeat!),
                ),
              ),
            Positioned.fromRect(rect: plan.door, child: _door()),
          ],
        );
      },
    );
  }
}

/// The dark rubber plate at the foot of every fridge. Here it is the way
/// around.
class KickPlate extends StatelessWidget {
  const KickPlate({
    super.key,
    required this.tab,
    required this.onTab,
    required this.onAdd,
  });
  final HomeTab tab;
  final ValueChanged<HomeTab> onTab;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    Widget item(HomeTab t, Glyph glyph, String label) {
      final on = t == tab;
      final color = on ? Colors.white : const Color(0xFFC3C8E4);
      return Expanded(
        child: Press(
          onTap: () => onTab(t),
          selected: on,
          label: label,
          radius: 12,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                height: 3,
                width: on ? 30 : 0,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 7),
              GlyphIcon(glyph, color: color, size: 25),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.35),
                  style: Type.small.copyWith(
                    fontSize: 13,
                    height: 1.2,
                    color: color,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    }

    return CustomPaint(
      painter: const _PlatePainter(),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 5, 6, 0),
              child: Row(
                children: [
                  item(HomeTab.fridge, Glyph.fridge, 'Fridge'),
                  item(HomeTab.list, Glyph.list, 'List'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Press(
                      onTap: onAdd,
                      label: 'Add a bill or something else',
                      radius: 28,
                      child: const CustomPaint(
                        size: Size(56, 60),
                        painter: _AddPainter(),
                      ),
                    ),
                  ),
                  item(HomeTab.settle, Glyph.settle, 'Settle up'),
                  item(HomeTab.flat, Glyph.flat, 'Flat'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlatePainter extends CustomPainter {
  const _PlatePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(r, Paint()..color = const Color(0xFF262D5E));
    // Louvres.
    final dark = Paint()..color = const Color(0xFF1C2250);
    for (var y = 9.0; y < size.height; y += 9) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 3), dark);
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, 3),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF4F7F9), Color(0xFF8E99A8)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, 3)),
    );
  }

  @override
  bool shouldRepaint(_PlatePainter old) => false;
}

/// A tomato-red magnet with a plus on it.
class _AddPainter extends CustomPainter {
  const _AddPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2 - 2);
    final p = plastics.first;
    canvas.drawCircle(c + const Offset(0, 4), 25, Paint()..color = p.side);
    canvas.drawCircle(c, 25, Paint()..color = p.face);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: 21.5),
      -2.5,
      1,
      false,
      Paint()
        ..color = const Color(0xA6FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    final line = Paint()
      ..color = Colors.white
      ..strokeWidth = 4.6
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(c - const Offset(9.5, 0), c + const Offset(9.5, 0), line)
      ..drawLine(c - const Offset(0, 9.5), c + const Offset(0, 9.5), line);
  }

  @override
  bool shouldRepaint(_AddPainter old) => false;
}
