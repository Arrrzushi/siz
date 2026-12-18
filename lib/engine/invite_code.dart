import 'dart:math';

/// Letters and digits that survive being read aloud or copied off a screen:
/// no 0/O, 1/I/L, 5/S, 8/B, 2/Z or U/V.
const String inviteAlphabet = '34679ACDEFGHJKMNPQRTWXY';
const int inviteLength = 8;
const Duration inviteLife = Duration(days: 3);

String newInviteCode([Random? random]) {
  final r = random ?? Random.secure();
  return String.fromCharCodes([
    for (var i = 0; i < inviteLength; i++)
      inviteAlphabet.codeUnitAt(r.nextInt(inviteAlphabet.length)),
  ]);
}

String showInviteCode(String code) => code.length == inviteLength
    ? '${code.substring(0, 4)} ${code.substring(4)}'
    : code;

/// Accepts a typed code or the text of a scanned QR. Null if it is neither.
String? readInviteCode(String input) {
  var text = input.trim();
  final uri = Uri.tryParse(text);
  if (uri != null && uri.scheme.toLowerCase() == 'siz') {
    text = uri.queryParameters['code'] ?? '';
  }
  text = text.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
  if (text.length != inviteLength) return null;
  return text.split('').every(inviteAlphabet.contains) ? text : null;
}

String inviteQrText(String code) => 'siz://join?code=$code';
