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

/// Money string ("210.50") to whole paise (21050), for exact sums. Null when it is not a number.
int? toPaise(String v) {
  final m = RegExp(r'^\s*(-?)(\d+)(?:\.(\d{1,2}))?\s*$').firstMatch(v);
  if (m == null) return null;
  final rupees = int.parse(m.group(2)!);
  final frac = (m.group(3) ?? '').padRight(2, '0');
  final p = rupees * 100 + int.parse(frac);
  return m.group(1) == '-' ? -p : p;
}

/// Whole paise (21050) to the API's money string ("210.50").
String fromPaise(int p) {
  final sign = p < 0 ? '-' : '';
  final a = p.abs();
  return '$sign${a ~/ 100}.${(a % 100).toString().padLeft(2, '0')}';
}

/// WhatsApp chat with the guest, with the feedback link typed in. Staff press Send themselves.
Uri feedbackWhatsAppUri(String mobile10, String restaurant, String url) {
  final where = restaurant.isEmpty ? 'us' : restaurant;
  final text = 'Thank you for visiting $where! How was your meal? $url';
  return Uri.https('wa.me', '/91$mobile10', {'text': text});
}
