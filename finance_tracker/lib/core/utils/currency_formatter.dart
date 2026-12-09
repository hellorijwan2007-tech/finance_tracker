import 'package:intl/intl.dart';

/// Formats an amount stored as integer paisa using Nepalese rupees.
String formatNprAmount(int amountInPaisa) {
  final amountInRupees = amountInPaisa / 100;
  return NumberFormat.currency(
    locale: 'en_IN',
    symbol: 'रु ',
    decimalDigits: 2,
  ).format(amountInRupees);
}
