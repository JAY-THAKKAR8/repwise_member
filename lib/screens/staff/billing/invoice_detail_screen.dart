import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../format.dart';
import '../../../theme.dart';
import 'credit_note_detail_screen.dart';
import 'invoice_detail_cubit.dart';
import 'invoice_detail_repository.dart';
import 'record_payment_screen.dart' show billingMethods;

String _inr2(num paise) => NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2).format(paise / 100);

const _ones = ['', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten', 'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen'];
const _tens = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'];
String _two(int n) => n < 20 ? _ones[n] : '${_tens[n ~/ 10]}${n % 10 != 0 ? ' ${_ones[n % 10]}' : ''}';
String _three(int n) => n >= 100 ? '${_ones[n ~/ 100]} Hundred${n % 100 != 0 ? ' ${_two(n % 100)}' : ''}' : _two(n);

/// Indian-numbering amount-in-words (crore/lakh/thousand), mirrors the web's invoice page.
String amountInWords(num paise) {
  var r = (paise ~/ 100);
  final p = paise.round() % 100;
  if (r == 0 && p == 0) return 'Zero rupees only';
  final parts = <String>[];
  final cr = r ~/ 10000000;
  r %= 10000000;
  final lk = r ~/ 100000;
  r %= 100000;
  final th = r ~/ 1000;
  r %= 1000;
  if (cr > 0) parts.add('${_three(cr)} Crore');
  if (lk > 0) parts.add('${_two(lk)} Lakh');
  if (th > 0) parts.add('${_two(th)} Thousand');
  if (r > 0) parts.add(_three(r));
  return 'Rupees ${parts.join(' ')}${p > 0 ? ' and ${_two(p)} Paise' : ''} only';
}

/// GST invoice — mirrors the mockup: pill back button + number/status header, a
/// white receipt card (gym header, billed-to/tax-invoice row, line items,
/// taxable/CGST/SGST totals, amount-in-words, last-payment strip, footer),
/// Send-on-WhatsApp + Credit note/Void actions. All data (gymSnapshot,
/// memberSnapshot, line SAC/taxable/GST) is already embedded on the invoice
/// document, same as the web's /invoice/[id] page — no new backend endpoint.
class InvoiceDetailScreen extends StatelessWidget {
  final String invoiceId;
  const InvoiceDetailScreen({super.key, required this.invoiceId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => InvoiceDetailCubit(const InvoiceDetailRepository(), invoiceId)..load(),
      child: const _InvoiceDetailView(),
    );
  }
}

class _InvoiceDetailView extends StatelessWidget {
  const _InvoiceDetailView();

  Future<void> _void(BuildContext context) async {
    final cubit = context.read<InvoiceDetailCubit>();
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Void this invoice?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('For mistakes caught before any payment. The invoice number stays used and is marked void.'),
            const SizedBox(height: 12),
            TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Void invoice')),
        ],
      ),
    );
    if (confirmed != true || reasonCtrl.text.trim().length < 3) return;
    await cubit.voidInvoice(reasonCtrl.text.trim());
  }

  Future<void> _creditNote(BuildContext context, Map<String, dynamic> invoice) async {
    final cubit = context.read<InvoiceDetailCubit>();
    final creditable = ((invoice['total'] ?? 0) as num) - ((invoice['credited'] ?? 0) as num);
    final amountCtrl = TextEditingController(text: (creditable / 100).toString());
    final reasonCtrl = TextEditingController();
    String method = 'upi';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Issue a credit note'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: amountCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: 'Amount to credit', helperText: 'Up to ${inr(creditable / 100)}')),
              const SizedBox(height: 12),
              TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason', hintText: 'e.g. Plan cancelled, billing mistake')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: method,
                decoration: const InputDecoration(labelText: 'Refund method (if any)'),
                items: billingMethods.map((m) => DropdownMenuItem(value: m, child: Text(m.toUpperCase()))).toList(),
                onChanged: (v) => setDialogState(() => method = v ?? method),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Issue')),
          ],
        ),
      ),
    );
    final amount = double.tryParse(amountCtrl.text);
    if (confirmed != true || amount == null || amount <= 0 || reasonCtrl.text.trim().length < 3) return;
    final paise = (amount * 100).round();
    final paid = ((invoice['paid'] ?? 0) as num).toInt();
    final refund = (paid - (creditable - paise)).clamp(0, paid);
    final body = <String, dynamic>{'amount': paise, 'reason': reasonCtrl.text.trim()};
    if (refund > 0) body['refund'] = {'method': method};
    await cubit.creditNote(body);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<InvoiceDetailCubit, InvoiceDetailState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<InvoiceDetailCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final data = state.data;
        final invoice = data != null ? (data['invoice'] as Map).cast<String, dynamic>() : null;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) Navigator.of(context).pop(state.changed);
          },
          child: Scaffold(
            backgroundColor: c.bg,
            body: SafeArea(
              child: state.error != null
                  ? Center(child: Text(state.error!, style: TextStyle(color: c.danger)))
                  : invoice == null
                      ? const Center(child: CircularProgressIndicator())
                      : _body(context, state.changed, data!, invoice),
            ),
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, bool changed, Map<String, dynamic> data, Map<String, dynamic> invoice) {
    final c = context.colors;
    final gym = (invoice['gymSnapshot'] as Map?)?.cast<String, dynamic>() ?? {};
    final member = (invoice['memberSnapshot'] as Map?)?.cast<String, dynamic>() ?? {};
    final lines = (invoice['lines'] as List?) ?? [];
    final payments = (data['payments'] as List?) ?? [];
    final creditNotes = (data['creditNotes'] as List?) ?? [];
    final tax = invoice['kind'] == 'tax-invoice';
    final total = ((invoice['total'] ?? 0) as num);
    final paid = ((invoice['paid'] ?? 0) as num);
    final credited = ((invoice['credited'] ?? 0) as num);
    final balance = (total - credited - paid).clamp(0, total);
    final status = invoice['status']?.toString() ?? '';
    final canVoid = status != 'void' && paid == 0 && credited == 0;
    final canCredit = status != 'void' && status != 'credited' && (paid > 0 || credited > 0);
    final lastPayment = payments.isNotEmpty ? (payments.last as Map).cast<String, dynamic>() : null;
    final memberName = member['name']?.toString() ?? '';
    final msg = Uri.encodeComponent(
        'Hi ${memberName.split(' ').first}, here is your receipt from ${gym['name']}.\nInvoice ${invoice['number']} · ${formatDate(invoice['date'] as String?)}\nTotal ${inr(total / 100)} · Paid ${inr(paid / 100)}${balance > 0 ? ' · Due ${inr(balance / 100)}' : ''}\nThank you!');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => Navigator.of(context).pop(changed),
            child: Container(width: 44, height: 44, decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(14)), child: Icon(Icons.arrow_back_ios_new, size: 16, color: c.accent)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(invoice['number']?.toString() ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  Text('${tax ? 'Tax invoice' : 'Bill of supply'} · ${status[0].toUpperCase()}${status.substring(1)}', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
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
                      Text(gym['name']?.toString() ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                      if ((gym['address'] ?? '').toString().isNotEmpty) Text(gym['address'].toString(), style: TextStyle(color: c.muted, fontSize: 12.5)),
                      Text([gym['phone'], if (tax && (gym['gstin'] ?? '').toString().isNotEmpty) 'GSTIN ${gym['gstin']}'].where((e) => (e ?? '').toString().isNotEmpty).join(' · '), style: TextStyle(color: c.muted, fontSize: 12.5)),
                    ],
                  ),
                ),
                StatusBadgeFor(status: status),
              ]),
              const Divider(height: 28),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('BILLED TO', style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                      const SizedBox(height: 4),
                      Text(memberName, style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text([member['code'], member['phone']].where((e) => (e ?? '').toString().isNotEmpty).join(' · '), style: TextStyle(color: c.muted, fontSize: 12.5)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(tax ? 'TAX INVOICE' : 'BILL OF SUPPLY', style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                    const SizedBox(height: 4),
                    Text(invoice['number']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(formatDate(invoice['date'] as String?), style: TextStyle(color: c.muted, fontSize: 12.5)),
                  ],
                ),
              ]),
              if (tax && (invoice['placeOfSupply'] ?? '').toString().isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 8), child: Text('Place of supply: ${invoice['placeOfSupply']}', style: TextStyle(color: c.muted, fontSize: 12.5))),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(children: [
                  Expanded(flex: 3, child: Text('DESCRIPTION', style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700))),
                  Expanded(flex: 2, child: Text(tax ? 'TAXABLE' : 'AMOUNT', textAlign: TextAlign.right, style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700))),
                ]),
              ),
              ...lines.map((l) {
                final m = (l as Map).cast<String, dynamic>();
                final discount = ((m['discount'] ?? 0) as num);
                return Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m['description']?.toString() ?? ''),
                          if (discount > 0) Text('Discount ${inr(discount / 100)}', style: TextStyle(color: c.muted, fontSize: 12)),
                        ],
                      ),
                    ),
                    Expanded(flex: 2, child: Text(_inr2((tax ? m['taxable'] : m['total']) ?? m['total'] ?? 0), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600))),
                  ]),
                );
              }),
              const SizedBox(height: 10),
              if (tax) ...[
                _totalRow('Taxable value', _inr2(invoice['subtotal'] ?? 0), c),
                if (((invoice['cgst'] ?? 0) as num) > 0) _totalRow('CGST', _inr2(invoice['cgst'] ?? 0), c),
                if (((invoice['sgst'] ?? 0) as num) > 0) _totalRow('SGST', _inr2(invoice['sgst'] ?? 0), c),
                if (((invoice['igst'] ?? 0) as num) > 0) _totalRow('IGST', _inr2(invoice['igst'] ?? 0), c),
                const Divider(height: 20),
              ],
              _totalRow('Total', _inr2(total), c, bold: true),
              if (credited > 0) _totalRow('Credit notes', '− ${_inr2(credited)}', c),
              Text('Amount in words: ${amountInWords(total)}', style: TextStyle(color: c.muted, fontSize: 12.5)),
              if (lastPayment != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
                  child: Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Paid by ${(lastPayment['method'] ?? '').toString().toUpperCase()} · ${formatDate(lastPayment['at'] as String?)}, ${formatTime(lastPayment['at'] as String?)}'),
                          Text('Balance due', style: TextStyle(color: balance > 0 ? c.danger : c.muted, fontWeight: balance > 0 ? FontWeight.w700 : null)),
                        ],
                      ),
                    ),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(_inr2(lastPayment['amount'] ?? 0), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(_inr2(balance), style: TextStyle(fontWeight: FontWeight.w800, fontSize: balance > 0 ? 16 : 14, color: balance > 0 ? c.danger : null)),
                    ]),
                  ]),
                ),
              ],
              const SizedBox(height: 14),
              Text('This is a computer-generated document and needs no signature.', style: TextStyle(color: c.muted, fontSize: 11.5)),
            ],
          ),
        ),
        if (creditNotes.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Credit notes', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          ...creditNotes.map((n) {
            final m = (n as Map).cast<String, dynamic>();
            return Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                title: Text(m['number']?.toString() ?? ''),
                subtitle: Text('${formatDate(m['date'] as String?)} · ${m['reason']}'),
                trailing: Text('− ${inr(((m['amount'] ?? 0) as num) / 100)}'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CreditNoteDetailScreen(creditNoteId: m['_id'].toString()))),
              ),
            );
          }),
        ],
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1F9D55), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () => launchUrl(Uri.parse('https://wa.me/91${member['phone']}?text=$msg'), mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.chat_outlined),
              label: const Text('Send on WhatsApp', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
          if (canCredit || canVoid) ...[
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: c.danger, padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: canCredit ? () => _creditNote(context, invoice) : () => _void(context),
                child: Text(canCredit ? 'Credit note' : 'Void'),
              ),
            ),
          ],
        ]),
      ],
    );
  }

  Widget _totalRow(String label, String value, RepwiseColorSet c, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          SizedBox(width: 130, child: Text(label, textAlign: TextAlign.left, style: TextStyle(color: bold ? c.ink : c.muted, fontWeight: bold ? FontWeight.w800 : FontWeight.w500, fontSize: bold ? 16 : 13.5))),
          SizedBox(width: 110, child: Text(value, textAlign: TextAlign.right, style: TextStyle(color: c.ink, fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: bold ? 16 : 13.5))),
        ]),
      );
}

/// Small inline status chip for invoice statuses (paid/partial/unpaid/void/credited).
class StatusBadgeFor extends StatelessWidget {
  final String status;
  const StatusBadgeFor({super.key, required this.status});
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (bg, fg) = switch (status) {
      'paid' => (c.okSoft, c.ok),
      'partial' => (c.warnSoft, c.warn),
      'unpaid' => (c.dangerSoft, c.danger),
      _ => (c.surface2, c.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(status.isEmpty ? '' : '${status[0].toUpperCase()}${status.substring(1)}', style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}
