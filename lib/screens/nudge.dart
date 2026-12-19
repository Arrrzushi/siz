import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../platform/share.dart';
import '../widgets/controls.dart';

/// A message to send yourself, from your own chat app. SIZ never writes to
/// anybody.
Future<void> nudge(BuildContext context, String words) async {
  final result = await shareText(words);
  if (result != Shared.failed) return;
  await Clipboard.setData(ClipboardData(text: words));
  if (context.mounted) say(context, 'The message is copied. Paste it in your chat.');
}
