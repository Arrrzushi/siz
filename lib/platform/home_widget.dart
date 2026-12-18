import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../engine/chore_rota.dart';
import '../engine/money.dart';
import '../fridge/art/chore_art.dart';
import '../state/flat_store.dart';
import '../theme/look.dart';

/// Hands the Android home screen widget what it needs to draw itself.
///
/// The drawing is done natively in TodoWidgetProvider.kt. It gets the same
/// vector drawings as the app, as path data, so the magnets match.
abstract final class HomeWidget {
  static const _channel = MethodChannel('com.siz.siz/widget');
  static void Function(String where)? onOpen;
  static String _last = '';

  static bool get _here =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> push(FlatStore store) async {
    if (!_here) return;
    final text = jsonEncode(snapshot(store));
    if (text == _last) return;
    _last = text;
    try {
      await _channel.invokeMethod<void>('update', text);
    } on PlatformException {
      // The widget keeps showing the last thing it was given.
    } on MissingPluginException {
      // Running without the Android host, in tests for example.
    }
  }

  static Future<void> clear() async {
    if (!_here) return;
    _last = '';
    try {
      await _channel.invokeMethod<void>('update', null);
    } on PlatformException {
      // Nothing to clear.
    } on MissingPluginException {
      // Nothing to clear.
    }
  }

  /// Where the widget was tapped, if that is what started the app.
  static Future<String?> openedFrom() async {
    if (!_here) return null;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'open') onOpen?.call(call.arguments as String);
    });
    try {
      return await _channel.invokeMethod<String>('openedFrom');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Map<String, Object?> snapshot(FlatStore store) {
    final data = store.data;
    final enamel = Enamel.of(data.flat.enamel);
    final net = data.balances[store.me] ?? 0;
    String hex(Color c) =>
        '#${c.toARGB32().toRadixString(16).padLeft(8, '0')}';
    final next = data.chores.where((c) => !c.isDone).take(3);
    return {
      'flat': data.flat.name,
      'base': hex(enamel.base),
      'light': hex(enamel.light),
      'deep': hex(enamel.deep),
      'headline': net < 0
          ? 'You owe'
          : net > 0
          ? 'You get back'
          : 'You are',
      'amount': net == 0 ? 'all square' : formatMoney(net.abs(), data.flat.currency),
      'chores': [
        for (final c in next)
          {
            'name': c.name,
            'who': c.turn == store.me ? 'You' : data.flat.mate(c.turn).name,
            // The widget works out "today" or "late" itself, so it stays right
            // even if the app is not opened for days.
            'due': dayOf(c.due).toIso8601String().substring(0, 10),
            'art': [
              for (final l in choreKind(c.art).art.layers)
                {
                  'd': l.d,
                  if (l.fill != null) 'fill': hex(l.fill!),
                  'line': l.outline,
                },
            ],
          },
      ],
    };
  }
}
