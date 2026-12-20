import 'package:intl/intl.dart';

final _inr = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
);

/// Formats a money string from the API ("1234.50") as "₹1,234.50". No float maths is done on it.
String money(String v) {
  final n = num.tryParse(v);
  return n == null ? v : _inr.format(n);
}

String timeOf(DateTime? d) =>
    d == null ? '' : DateFormat('hh:mm a').format(d.toLocal());

String dateOf(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
