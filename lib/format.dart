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

/// "3 h ago" / "yesterday" / "5 days ago" — mirrors apps/web/src/lib/format.ts's ago().
String ago(String? iso) {
  if (iso == null || iso.isEmpty) return 'never';
  final d = DateTime.tryParse(iso);
  if (d == null) return 'never';
  final diff = DateTime.now().difference(d).inSeconds;
  if (diff < 60) return 'just now';
  if (diff < 3600) return '${diff ~/ 60} min ago';
  if (diff < 86400) return '${diff ~/ 3600} h ago';
  final days = diff ~/ 86400;
  return days == 1 ? 'yesterday' : '$days days ago';
}
