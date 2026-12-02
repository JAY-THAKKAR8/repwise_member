import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/share_links.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'invoice_detail_screen.dart';
import 'invoices_cubit.dart';
import 'invoices_repository.dart';
import 'new_invoice_screen.dart';
import 'quick_upi_card.dart';

const invoiceStatusTabs = ['all', 'unpaid', 'partial', 'paid', 'void'];
String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

void _sendReminder(Map<String, dynamic> gym, Map<String, dynamic> memberSnapshot, String invoiceNumber, int owedPaise) {
  final phone = memberSnapshot['phone']?.toString() ?? '';
  final firstName = (memberSnapshot['name']?.toString() ?? '').split(' ').first;
  final upiId = gym['upiId']?.toString() ?? '';
  final gymName = gym['name']?.toString() ?? '';
  final text = upiId.isNotEmpty
      ? 'Hi $firstName, invoice $invoiceNumber has ${inr(owedPaise / 100)} pending at $gymName. Tap to pay with any UPI app: ${payPageLink(upiId, gymName, owedPaise, 'Invoice $invoiceNumber')}'
      : 'Hi $firstName, invoice $invoiceNumber has ${inr(owedPaise / 100)} pending. You can pay by UPI or at the front desk. Thank you!';
  launchUrl(Uri.parse(waLink(phone, text)), mode: LaunchMode.externalApplication);
}

/// Invoice ledger with status filter + GST identity (billing.ts GET /invoices).
/// Infinite-scroll paginated — the API caps a page at 100, and gyms like this
/// one can have hundreds of invoices. Bloc/Cubit-converted.
class InvoicesTab extends StatelessWidget {
  const InvoicesTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => InvoicesCubit(const InvoicesRepository())..load(),
      child: const _InvoicesView(),
    );
  }
}

class _InvoicesView extends StatefulWidget {
  const _InvoicesView();
  @override
  State<_InvoicesView> createState() => _InvoicesViewState();
}

class _InvoicesViewState extends State<_InvoicesView> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) context.read<InvoicesCubit>().loadMore();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<InvoicesCubit, InvoicesState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
      },
      builder: (context, state) {
        final cubit = context.read<InvoicesCubit>();
        return Scaffold(
          floatingActionButton: FloatingActionButton(
            heroTag: 'invoices-fab',
            onPressed: () async {
              final created = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const NewInvoiceScreen()));
              if (created == true) cubit.load();
            },
            child: const Icon(Icons.receipt_long),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      decoration: const InputDecoration(hintText: 'Search invoice no., member, phone', prefixIcon: Icon(Icons.search), isDense: true),
                      onChanged: cubit.setSearch,
                    ),
                  ),
                  const SizedBox(width: 10),
                  DateRangeButton(from: state.from, to: state.to, onChanged: (r) => cubit.setDateRange(r.from, r.to)),
                ]),
              ),
              if (state.gym.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text('Quick UPI payment link', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      leading: Icon(Icons.qr_code, size: 20, color: c.accent),
                      children: [QuickUpiCard(gym: state.gym)],
                    ),
                  ),
                ),
              SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  children: invoiceStatusTabs.map((s) {
                    final count = state.statusCounts[s];
                    final selected = state.status == s;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(count != null ? '${_cap(s)} ($count)' : _cap(s), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        selected: selected,
                        showCheckmark: false,
                        selectedColor: RepwiseColors.plum,
                        labelStyle: TextStyle(color: selected ? Colors.white : c.ink, fontSize: 14, fontWeight: FontWeight.w600),
                        onSelected: (_) => cubit.setStatus(s),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const Divider(height: 1),
              if (state.loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: state.loading && state.firstLoad
                    ? const Center(child: CircularProgressIndicator())
                    : state.error != null && state.firstLoad
                        ? Center(child: Text(state.error!, style: TextStyle(color: c.danger)))
                        : RefreshIndicator(
                            onRefresh: cubit.load,
                            child: ListView.builder(
                              controller: _scroll,
                              itemCount: state.items.isEmpty ? 1 : state.items.length + (state.hasMore ? 1 : 0),
                              itemBuilder: (context, i) {
                                if (state.items.isEmpty) return const EmptyRow('No invoices here.');
                                if (i >= state.items.length) {
                                  return const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
                                }
                                final m = (state.items[i] as Map).cast<String, dynamic>();
                                final total = ((m['total'] ?? 0) as num);
                                final paid = ((m['paid'] ?? 0) as num);
                                final credited = ((m['credited'] ?? 0) as num);
                                final owed = (total - credited - paid).clamp(0, total);
                                final voided = m['status'] == 'void' || m['status'] == 'credited';
                                final memberSnapshot = (m['memberSnapshot'] as Map?)?.cast<String, dynamic>();
                                return ListTile(
                                  title: Text(m['number']?.toString() ?? '', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, decoration: voided ? TextDecoration.lineThrough : null, color: voided ? c.muted : null)),
                                  subtitle: Text('${memberSnapshot?['name'] ?? ''} · ${formatDate(m['date'] as String?)}', style: const TextStyle(fontSize: 13)),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (m['status'] == 'paid')
                                        const StatusBadge(label: 'Paid', tone: BadgeTone.active)
                                      else if (voided)
                                        StatusBadge(label: m['status'] == 'void' ? 'Void' : 'Credit note', tone: BadgeTone.expired)
                                      else
                                        StatusBadge(label: 'Due ${inr(owed / 100)}', tone: BadgeTone.due),
                                      if (!voided && owed > 0 && (memberSnapshot?['phone'] ?? '').toString().isNotEmpty) ...[
                                        const SizedBox(width: 4),
                                        IconButton(
                                          visualDensity: VisualDensity.compact,
                                          icon: Icon(Icons.chat_outlined, size: 18, color: c.ok),
                                          tooltip: 'WhatsApp payment reminder',
                                          onPressed: () => _sendReminder(state.gym, memberSnapshot!, m['number']?.toString() ?? '', owed.toInt()),
                                        ),
                                      ],
                                    ],
                                  ),
                                  onTap: () async {
                                    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoiceId: m['_id'].toString())));
                                    if (changed == true) cubit.load();
                                  },
                                );
                              },
                            ),
                          ),
              ),
            ],
          ),
        );
      },
    );
  }
}
