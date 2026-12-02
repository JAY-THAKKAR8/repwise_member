import 'package:flutter/material.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'billing/dues_tab.dart';
import 'billing/invoices_tab.dart';
import 'billing/new_invoice_screen.dart';
import 'billing/receipts_tab.dart';
import 'reports/export_screen.dart';

/// Payments — mirrors the mockup: bold header + "Collect" pill button, pill
/// segmented tabs (Ledger/Dues/Receipts). apps/api's billing.ts in full
/// (invoice ledger, ad-hoc invoices, credit notes, void, day-close PDF, dues+pay).
class StaffBillingScreen extends StatefulWidget {
  const StaffBillingScreen({super.key});
  @override
  State<StaffBillingScreen> createState() => _StaffBillingScreenState();
}

class _StaffBillingScreenState extends State<StaffBillingScreen> {
  int _tab = 0;
  static const _tabs = [InvoicesTab(), DuesTab(), ReceiptsTab()];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Payments', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                    Text('Tax invoices & receipts', style: TextStyle(color: context.colors.muted, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Export GST ledger',
                icon: const Icon(Icons.file_download_outlined),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExportScreen())),
              ),
              const SizedBox(width: 4),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () async {
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NewInvoiceScreen()));
                  if (mounted) setState(() {});
                },
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Collect'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: PillTabs(labels: const ['Ledger', 'Dues', 'Receipts'], selected: _tab, onChanged: (i) => setState(() => _tab = i)),
        ),
        const SizedBox(height: 8),
        Expanded(child: IndexedStack(index: _tab, children: _tabs)),
      ],
    );
  }
}
