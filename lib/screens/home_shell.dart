import 'dart:async';

import 'package:flutter/material.dart';

import '../data/flat_repository.dart';
import '../fridge/art/glyphs.dart';
import '../fridge/door_paint.dart';
import '../fridge/fridge_view.dart';
import '../fridge/receipt_view.dart';
import '../models/models.dart';
import '../platform/home_widget.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../widgets/controls.dart';
import 'bill_page.dart';
import 'chore_page.dart';
import 'flat_tab.dart';
import 'list_tab.dart';
import 'page.dart';
import 'settle_tab.dart';

enum HomeTab { fridge, list, settle, flat }

/// The fridge, the kick plate under it, and the pages it leads to. With room
/// to spare, the fridge stays put on the left and the pages open beside it.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.store});
  final FlatStore store;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  HomeTab _tab = HomeTab.fridge;
  final _fridge = FridgeController();
  int _listKey = 0;
  ListPart _part = ListPart.bills;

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

  void _changed() {
    if (!_store.hasFlat) {
      if (_store.state is FridgeEmpty) unawaited(HomeWidget.clear());
      return;
    }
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
    if (tab == HomeTab.fridge) _fridge.open = false;
    setState(() => _tab = tab);
  }

  void _openList(ListPart part) => setState(() {
    _part = part;
    _listKey++;
    _tab = HomeTab.list;
  });

  Future<void> _addBill({Bill? edit, String title = ''}) async {
    final saved = await openPage<Bill>(
      context,
      (_) => BillPage(store: _store, bill: edit, title: title),
    );
    if (saved == null || !mounted) return;
    _fridge.open = false;
    say(context, '${saved.title} is on the fridge.');
  }

  Future<void> _addChore([Chore? edit]) async {
    await openPage<bool>(context, (_) => ChorePage(store: _store, chore: edit));
  }

  Future<void> _add() async {
    final pick = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      barrierColor: const Color(0x8C1F2766),
      constraints: const BoxConstraints(maxWidth: 480),
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (key, glyph, title, body) in const [
                (
                  'bill',
                  Glyph.receipt,
                  'A bill',
                  'Someone paid and it needs splitting',
                ),
                (
                  'chore',
                  Glyph.check,
                  'A chore',
                  'It goes round the flat by itself',
                ),
                (
                  'shop',
                  Glyph.bag,
                  'Shopping',
                  'Something to buy, on a shelf inside',
                ),
              ])
                Press(
                  onTap: () => Navigator.pop(context, key),
                  radius: 12,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(child: GlyphIcon(glyph, size: 30)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: Type.heading),
                              Text(body, style: Type.small),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (pick) {
      case 'bill':
        await _addBill();
      case 'chore':
        await _addChore();
      case 'shop':
        setState(() => _tab = HomeTab.fridge);
        _fridge.open = true;
    }
  }

  void _showBill(Bill bill) => unawaited(
    showReceipt(context, _store, bill, onEdit: (b) => _addBill(edit: b)),
  );

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 900;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          if (!_store.hasFlat) return const SizedBox();
          return wide ? _wide(width) : _narrow();
        },
      ),
      // In the scaffold's own slot, so messages sit above it, not on it.
      bottomNavigationBar: ListenableBuilder(
        listenable: _store,
        builder: (context, _) => _store.hasFlat
            ? KickPlate(
                tab: wide && _tab == HomeTab.fridge ? HomeTab.list : _tab,
                onTab: _go,
                onAdd: _add,
                showFridge: !wide,
              )
            : const SizedBox(),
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

  Widget _fridgePane() {
    final enamel = Enamel.of(_store.flat.enamel);
    // Clipped, so the door swings behind the banner and not across it.
    return ClipRect(
      child: CustomPaint(
        painter: WallPainter(enamel),
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 470),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
                child: FridgeView(
                  key: ValueKey(_store.flat.id),
                  store: _store,
                  controller: _fridge,
                  onBill: _showBill,
                  onNote: () => _go(HomeTab.settle),
                  onClip: () => _openList(ListPart.bills),
                  onShoppingBill: () => _addBill(title: 'Groceries'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(HomeTab tab) => switch (tab) {
    HomeTab.list || HomeTab.fridge => ListTab(
      key: ValueKey('list$_listKey'),
      store: _store,
      part: _part,
      onBill: _showBill,
      onChore: _addChore,
      onAddBill: _addBill,
      onAddChore: _addChore,
    ),
    HomeTab.settle => SettleTab(store: _store, onAddBill: _addBill),
    HomeTab.flat => FlatTab(
      store: _store,
      onLeft: () => unawaited(_store.closeSample()),
    ),
  };

  Widget _narrow() => Column(
    children: [
      _banner(),
      Expanded(
        child: MediaQuery.removePadding(
          context: context,
          removeTop: _hasBanner,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Kept alive, so nothing on the door jumps when you come back.
              Offstage(
                offstage: _tab != HomeTab.fridge,
                child: TickerMode(
                  enabled: _tab == HomeTab.fridge,
                  child: _fridgePane(),
                ),
              ),
              if (_tab != HomeTab.fridge)
                Positioned.fill(
                  child: ColoredBox(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    child: _page(_tab),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _wide(double width) {
    final tab = _tab == HomeTab.fridge ? HomeTab.list : _tab;
    return Column(
      children: [
        _banner(),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: _hasBanner,
            child: Row(
              children: [
                SizedBox(
                  width: (width * .42).clamp(440.0, 620.0),
                  child: _fridgePane(),
                ),
                Expanded(
                  child: ColoredBox(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    child: _page(tab),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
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
    this.showFridge = true,
  });
  final HomeTab tab;
  final ValueChanged<HomeTab> onTab;
  final VoidCallback onAdd;
  final bool showFridge;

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
                  if (showFridge) item(HomeTab.fridge, Glyph.fridge, 'Fridge'),
                  item(HomeTab.list, Glyph.list, 'List'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Press(
                      onTap: onAdd,
                      label: 'Add something',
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
