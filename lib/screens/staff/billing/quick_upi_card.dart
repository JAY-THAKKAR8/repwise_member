import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/share_links.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';

/// Mirrors apps/web/src/components/billing.tsx's QuickUpi/UpiQr panel on the
/// Payments ledger tab: type a member's phone + amount, send a UPI pay link
/// on WhatsApp, or show the QR at the counter for them to scan directly.
class QuickUpiCard extends StatefulWidget {
  final Map<String, dynamic> gym;
  const QuickUpiCard({super.key, required this.gym});

  @override
  State<QuickUpiCard> createState() => _QuickUpiCardState();
}

class _QuickUpiCardState extends State<QuickUpiCard> {
  final _phoneCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  int get _paise => ((double.tryParse(_amountCtrl.text) ?? 0) * 100).round();
  String get _digits => _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');

  void _send() {
    final upiId = widget.gym['upiId']?.toString() ?? '';
    final gymName = widget.gym['name']?.toString() ?? '';
    if (upiId.isEmpty || _digits.length != 10 || _paise <= 0) return;
    final link = payPageLink(upiId, gymName, _paise, '$gymName payment');
    final gst = widget.gym['gstRegistered'] == true ? ' (GST included)' : '';
    launchUrl(Uri.parse(waLink(_digits, 'Hi! Here is the payment link for ${inr(_paise / 100)} at $gymName$gst. Tap to pay with any UPI app: $link')), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final upiId = widget.gym['upiId']?.toString() ?? '';
    final gymName = widget.gym['name']?.toString() ?? '';
    final ready = upiId.isNotEmpty && _digits.length == 10 && _paise > 0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.qr_code, size: 18, color: c.accent),
            const SizedBox(width: 8),
            const Expanded(child: Text('Quick UPI payment link', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
            if (widget.gym['gstRegistered'] == true) const StatusBadge(label: 'GST incl.', tone: BadgeTone.none),
          ]),
          const SizedBox(height: 4),
          Text('Send a UPI pay link on WhatsApp, or show the QR at the counter.', style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 12),
          if (upiId.isEmpty)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
              child: Text('Add your UPI ID in Settings → Gym to use this.', style: TextStyle(color: c.muted, fontSize: 13)),
            )
          else ...[
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Member mobile', isDense: true),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Amount', prefixText: '₹', isDense: true),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: ready ? _send : null,
                style: ElevatedButton.styleFrom(backgroundColor: c.ok, minimumSize: const Size(0, 44)),
                icon: const Icon(Icons.chat_outlined, size: 16),
                label: const Text('Send UPI'),
              ),
            ]),
            if (_paise > 0) ...[
              const SizedBox(height: 12),
              Row(children: [
                QrImageView(data: upiLink(upiId, gymName, _paise, '$gymName payment'), size: 96, backgroundColor: Colors.white),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Scan to pay ${inr(_paise / 100)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      const SizedBox(height: 2),
                      Text('Works with any UPI app. Ask for the 12-digit UTR and enter it as the reference.', style: TextStyle(color: c.muted, fontSize: 11)),
                    ],
                  ),
                ),
              ]),
            ],
          ],
        ],
      ),
    );
  }
}
