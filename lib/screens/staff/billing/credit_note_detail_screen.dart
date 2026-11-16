import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'invoice_detail_screen.dart';

String _inr2(num paise) => inr(paise / 100);

/// Credit note — mirrors the mockup: pill back header, a dark "CREDIT TOTAL"
/// hero, issued-to/date row, against-invoice chip, reason, taxable/CGST/SGST/
/// IGST breakdown, refund line, footer, Send-on-WhatsApp + Open-invoice
/// actions. All fields (gymSnapshot/memberSnapshot/amount/refund) are already
/// embedded on the credit note document (billing.ts GET /credit-notes/:id).
class CreditNoteDetailScreen extends StatefulWidget {
  final String creditNoteId;
  const CreditNoteDetailScreen({super.key, required this.creditNoteId});
  @override
  State<CreditNoteDetailScreen> createState() => _CreditNoteDetailScreenState();
}

class _CreditNoteDetailScreenState extends State<CreditNoteDetailScreen> {
  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/billing/credit-notes/${widget.creditNoteId}');
      if (mounted) setState(() => _data = r);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final data = _data;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: _error != null
            ? Center(child: Text(_error!, style: TextStyle(color: c.danger)))
            : data == null
                ? const Center(child: CircularProgressIndicator())
                : _body(context, data),
      ),
    );
  }

  Widget _body(BuildContext context, Map<String, dynamic> data) {
    final c = context.colors;
    final cn = (data['creditNote'] as Map).cast<String, dynamic>();
    final invoice = (data['invoice'] as Map?)?.cast<String, dynamic>();
    final gym = (cn['gymSnapshot'] as Map?)?.cast<String, dynamic>() ?? {};
    final member = (cn['memberSnapshot'] as Map?)?.cast<String, dynamic>() ?? {};
    final refund = (cn['refund'] as Map?)?.cast<String, dynamic>() ?? {};
    final tax = invoice?['kind'] == 'tax-invoice';
    final amount = (cn['amount'] ?? 0) as num;
    final refundAmount = (refund['amount'] ?? 0) as num;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => Navigator.of(context).pop(),
            child: Container(width: 44, height: 44, decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(14)), child: Icon(Icons.arrow_back_ios_new, size: 16, color: c.accent)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cn['number']?.toString() ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  Text('Credit note · ${member['name'] ?? ''}', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.lg), boxShadow: RepwiseShadows.card(Theme.of(context).brightness)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(gym['name']?.toString() ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                      Text([gym['address'], if ((gym['gstin'] ?? '').toString().isNotEmpty) 'GSTIN ${gym['gstin']}'].where((e) => (e ?? '').toString().isNotEmpty).join(' · '), style: TextStyle(color: c.muted, fontSize: 12.5)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(999)),
                  child: Text('Credit note', style: TextStyle(color: c.accent, fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: 14),
              GradientHeroCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('CREDIT TOTAL', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 0.5)),
                    const SizedBox(height: 6),
                    Text(_inr2(amount), style: const TextStyle(color: RepwiseColors.lime, fontSize: 28, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Text(amountInWords(amount), style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ISSUED TO', style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                      const SizedBox(height: 4),
                      Text(member['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text(member['code']?.toString() ?? '', style: TextStyle(color: c.muted, fontSize: 12.5)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('DATE', style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                    const SizedBox(height: 4),
                    Text(formatDate(cn['date'] as String?), style: const TextStyle(fontWeight: FontWeight.w800)),
                  ],
                ),
              ]),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('AGAINST INVOICE', style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                    const SizedBox(height: 4),
                    Text('${cn['invoiceNumber'] ?? ''}${invoice != null ? ' · ${formatDate(invoice['date'] as String?)}' : ''}', style: TextStyle(color: c.accent, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text('REASON', style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
              const SizedBox(height: 4),
              Text(cn['reason']?.toString() ?? ''),
              const Divider(height: 28),
              if (tax) ...[
                _row('Taxable value', _inr2(cn['taxable'] ?? 0), c),
                if (((cn['cgst'] ?? 0) as num) > 0) _row('CGST', _inr2(cn['cgst'] ?? 0), c),
                if (((cn['sgst'] ?? 0) as num) > 0) _row('SGST', _inr2(cn['sgst'] ?? 0), c),
                _row('IGST', _inr2(cn['igst'] ?? 0), c),
              ],
              const Divider(height: 20),
              _row('Credit total', _inr2(amount), c, bold: true),
              if (refundAmount > 0) _row('Refunded by ${(refund['method'] ?? '').toString().toUpperCase()}', _inr2(refundAmount), c),
              const SizedBox(height: 14),
              Text('This is a computer-generated document and needs no signature.', style: TextStyle(color: c.muted, fontSize: 11.5)),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1F9D55), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () => launchUrl(
                  Uri.parse('https://wa.me/91${member['phone']}?text=${Uri.encodeComponent('Hi ${(member['name'] ?? '').toString().split(' ').first}, a credit note of ${inr(amount / 100)} has been issued against invoice ${cn['invoiceNumber']}.\nReason: ${cn['reason']}')}'),
                  mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.chat_outlined),
              label: const Text('Send on WhatsApp', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
          if (invoice != null) ...[
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoiceId: cn['invoiceId'].toString()))),
                child: const Text('Open invoice'),
              ),
            ),
          ],
        ]),
      ],
    );
  }

  Widget _row(String label, String value, RepwiseColorSet c, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(color: bold ? c.ink : c.muted, fontWeight: bold ? FontWeight.w800 : FontWeight.w500, fontSize: bold ? 16 : 13.5))),
          Text(value, style: TextStyle(color: c.ink, fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: bold ? 16 : 13.5)),
        ]),
      );
}
