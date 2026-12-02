import 'app_config.dart';

/// Mirrors apps/web/src/lib/format.ts's waLink/payPageLink — same URL shapes,
/// so a link sent from the app opens identically to one sent from the web app.
String waLink(String phone, String text) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  final p = digits.length == 10 ? '91$digits' : digits;
  return 'https://wa.me/$p?text=${Uri.encodeComponent(text)}';
}

/// A universal (works on any phone, not just ones with a UPI app registered
/// for a custom scheme) pay link, served by the web app's own /pay page —
/// same reasoning as AppConfig.checkinUrl using webAppUrl, not the API's.
String payPageLink(String upiId, String payee, int paise, String note) {
  final params = {'pa': upiId, 'pn': payee, 'am': (paise / 100).toStringAsFixed(2), 'cu': 'INR', 'tn': note};
  final qs = params.entries.map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}').join('&');
  return '${AppConfig.webAppUrl}/pay?$qs';
}

/// Fills a gym's editable alert wording (Settings → WhatsApp alerts) —
/// {{token}} swapped for its value, missing tokens become ''. Mirrors
/// apps/web/src/components/alerts.tsx's render().
String renderTemplate(String? tpl, Map<String, String> vars) {
  return (tpl ?? '').replaceAllMapped(RegExp(r'\{\{(\w+)\}\}'), (m) => vars[m.group(1)] ?? '');
}

/// The raw `upi://pay` scheme link — only useful for a QR code a UPI app
/// scans directly (unlike payPageLink, this has no web fallback for a phone
/// without a UPI app, so it's for the counter QR, not a WhatsApp message).
String upiLink(String upiId, String payee, int paise, String note) {
  final params = {'pa': upiId, 'pn': payee, 'am': (paise / 100).toStringAsFixed(2), 'cu': 'INR', 'tn': note};
  final qs = params.entries.map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}').join('&');
  return 'upi://pay?$qs';
}
