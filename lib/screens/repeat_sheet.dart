import 'dart:async';

import 'package:flutter/material.dart';

import '../engine/money.dart';
import '../engine/split.dart';
import '../models/models.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';
import '../theme/words.dart';
import '../widgets/controls.dart';

/// What can be done about a bill that comes round by itself.
Future<void> showRepeat(
  BuildContext context,
  FlatStore store,
  Repeat repeat, {
  required void Function(Repeat) onFill,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.white,
  barrierColor: const Color(0x8C1F2766),
  constraints: const BoxConstraints(maxWidth: 520),
  builder: (sheet) => ListenableBuilder(
    listenable: store,
    builder: (_, _) {
      final r = store.hasFlat
          ? store.data.repeats.where((x) => x.id == repeat.id).firstOrNull
          : null;
      if (r == null) return const SizedBox(height: 1);
      final waiting = store.slips.any((s) => s.id == r.id);
      final payer = r.paidBy == store.me ? 'You pay' : '${store.flat.mate(r.paidBy).name} pays';
      final share = r.mode == SplitMode.equal
          ? 'split ${r.people.length} ways'
          : 'split by ${r.mode.label.toLowerCase()}';

      void close(String words, Undo undo) {
        Navigator.pop(sheet);
        if (context.mounted) {
          say(context, words, action: 'Undo', onAction: () => unawaited(undo()));
        }
      }

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(r.title, style: Type.heading.copyWith(fontSize: 24)),
              const SizedBox(height: 4),
              Text(
                '$payer ${r.ask ? 'whatever it comes to' : formatMoney(r.amount, store.currency)}, '
                '$share, ${r.every.label.toLowerCase()}.',
                style: Type.body,
              ),
              const SizedBox(height: 2),
              Text(
                waiting
                    ? 'It has come round and is waiting for its amount.'
                    : r.ask
                    ? 'On ${shortDate(r.next, r.next)} a slip goes up asking how much.'
                    : 'The next one goes up by itself on ${shortDate(r.next, r.next)}.',
                style: Type.small,
              ),
              const SizedBox(height: 14),
              Press(
                onTap: () => unawaited(store.saveRepeat(r.copyWith(ask: !r.ask))),
                label: 'The amount changes each time',
                toggled: r.ask,
                radius: 8,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 50),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('The amount changes each time', style: Type.strong),
                      ),
                      CheckMark(on: r.ask),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (waiting) ...[
                PressButton(
                  label: 'Fill in the amount',
                  wide: true,
                  onTap: () {
                    Navigator.pop(sheet);
                    onFill(r);
                  },
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    child: PressButton(
                      label: 'Skip the next one',
                      quiet: true,
                      wide: true,
                      onTap: () async => close('Skipped once.', await store.skipRound(r)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PressButton(
                      label: 'Stop it',
                      quiet: true,
                      danger: true,
                      wide: true,
                      onTap: () async => close(
                        '${r.title} will not come round again. Old bills stay.',
                        await store.stopRepeat(r),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  ),
);
