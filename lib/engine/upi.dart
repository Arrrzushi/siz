/// UPI links open the payer's own bank app with the details filled in. They
/// cannot tell us whether the money moved, so the app always asks afterwards.
library;

import 'money.dart';

final RegExp _upi = RegExp(r'^[a-zA-Z0-9._-]{2,256}@[a-zA-Z][a-zA-Z0-9.-]{1,63}$');

bool isUpiId(String value) => _upi.hasMatch(value.trim());

/// Builds `upi://pay?...`. Only rupees can move over UPI.
Uri? upiLink({
  required String payeeId,
  required String payeeName,
  required int amount,
  required Currency currency,
  required String note,
}) {
  if (currency != Currency.inr || amount <= 0 || !isUpiId(payeeId)) return null;
  final rupees = amount ~/ 100;
  final paise = (amount % 100).toString().padLeft(2, '0');
  final short = note.length > 50 ? note.substring(0, 50) : note;
  String q(String v) => Uri.encodeComponent(v);
  // Built by hand: several bank apps read "+" literally instead of as a space.
  return Uri.parse(
    'upi://pay?pa=${payeeId.trim()}&pn=${q(payeeName)}'
    '&am=$rupees.$paise&cu=INR&tn=${q(short)}',
  );
}
