import 'package:intl/intl.dart';

String inr(num value) {
  final f = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
  return f.format(value);
}

String formatDate(String? iso) {
  if (iso == null || iso.isEmpty) return '—';
  final d = DateTime.tryParse(iso);
  if (d == null) return '—';
  return DateFormat('d MMM yyyy').format(d.toLocal());
}

String formatTime(String? iso) {
  if (iso == null || iso.isEmpty) return '—';
  final d = DateTime.tryParse(iso);
  if (d == null) return '—';
  return DateFormat('h:mm a').format(d.toLocal());
}

/// Formats a 10-digit Indian mobile number as "+91 98765 43210" the way the web app does.
String phoneIN(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.length != 10) return phone;
  return '+91 ${digits.substring(0, 5)} ${digits.substring(5)}';
}
