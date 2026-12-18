import 'package:flutter/material.dart';

import '../fridge/art/glyphs.dart';
import '../theme/look.dart';
import '../widgets/controls.dart';

/// Plain page: a title, an optional way back, and a scrolling column that
/// never gets too wide to read.
class PlainPage extends StatelessWidget {
  const PlainPage({
    super.key,
    required this.title,
    required this.children,
    this.onClose,
    this.footer,
    this.controller,
    this.color,
  });
  final String title;
  final List<Widget> children;
  final VoidCallback? onClose;
  final Widget? footer;
  final ScrollController? controller;
  final Color? color;

  static const double maxWidth = 620;

  @override
  Widget build(BuildContext context) {
    final page = SafeArea(
      bottom: footer != null,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: maxWidth),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Semantics(
                                  header: true,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    child: Text(title, style: Type.title),
                                  ),
                                ),
                              ),
                              if (onClose != null)
                                IconPress(glyph: Glyph.close, label: 'Close', onTap: onClose!),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ...children,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (footer != null)
            Container(
              color: color ?? Theme.of(context).scaffoldBackgroundColor,
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: maxWidth),
                  child: footer,
                ),
              ),
            ),
        ],
      ),
    );
    return page;
  }
}

/// Small heading inside a page.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 26, bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Semantics(header: true, child: Text(text, style: Type.heading)),
        ),
        ?trailing,
      ],
    ),
  );
}

Future<T?> openPage<T>(BuildContext context, WidgetBuilder builder) {
  final wide = MediaQuery.sizeOf(context).width >= 760;
  if (wide) {
    return showDialog<T>(
      context: context,
      barrierColor: const Color(0x991F2766),
      builder: (context) => Dialog(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: SizedBox(
          width: 560,
          height: 760,
          child: ScaffoldMessenger(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Builder(builder: builder),
            ),
          ),
        ),
      ),
    );
  }
  return Navigator.of(context).push(
    MaterialPageRoute<T>(
      fullscreenDialog: true,
      builder: (context) => Scaffold(body: Builder(builder: builder)),
    ),
  );
}
