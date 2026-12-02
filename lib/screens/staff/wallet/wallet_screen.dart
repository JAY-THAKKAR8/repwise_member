import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'wallet_cubit.dart';
import 'wallet_repository.dart';

const _creditTypes = {'CREDIT_PURCHASE', 'FREE_GRANT', 'RELEASE', 'REFUND'};

/// WhatsApp messaging credits wallet — balance, recharge, ledger, delivered
/// messages log. Mirrors web's wallet.tsx (apps/api/src/routes/wallet.ts).
class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => WalletCubit(const WalletRepository())..load(),
      child: const _WalletView(),
    );
  }
}

class _WalletView extends StatefulWidget {
  const _WalletView();
  @override
  State<_WalletView> createState() => _WalletViewState();
}

class _WalletViewState extends State<_WalletView> {
  int _tab = 0;
  final _txnScroll = ScrollController();
  final _msgScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _txnScroll.addListener(_onTxnScroll);
    _msgScroll.addListener(_onMsgScroll);
  }

  @override
  void dispose() {
    _txnScroll.dispose();
    _msgScroll.dispose();
    super.dispose();
  }

  void _onTxnScroll() {
    if (_txnScroll.position.pixels > _txnScroll.position.maxScrollExtent - 300) context.read<WalletCubit>().loadMoreTransactions();
  }

  void _onMsgScroll() {
    if (_msgScroll.position.pixels > _msgScroll.position.maxScrollExtent - 300) context.read<WalletCubit>().loadMoreMessages();
  }

  Future<void> _recharge(BuildContext context, String packageId) async {
    final cubit = context.read<WalletCubit>();
    final url = await cubit.recharge(packageId);
    if (url != null) await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<WalletCubit, WalletState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<WalletCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        if (state.loading && state.firstLoad) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        if (state.error != null && state.firstLoad) return Scaffold(body: Center(child: Text(state.error!, style: TextStyle(color: c.danger))));
        final b = state.balance;
        final lowBalance = b['status'] == 'active' && ((b['balance'] ?? 0) as num) <= ((b['lowBalanceThreshold'] ?? 0) as num) && (b['lowBalanceThreshold'] ?? 0) != 0;
        return Scaffold(
          appBar: AppBar(title: const Text('Wallet')),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: PillTabs(labels: const ['Overview', 'Transactions', 'Messages'], selected: _tab, onChanged: (i) => setState(() => _tab = i)),
              ),
              if (state.loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: IndexedStack(
                  index: _tab,
                  children: [
                    _overview(context, c, state, b, lowBalance),
                    _transactions(c, state),
                    _messages(c, state),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _overview(BuildContext context, RepwiseColorSet c, WalletState state, Map<String, dynamic> b, bool lowBalance) {
    final cubit = context.read<WalletCubit>();
    return RefreshIndicator(
      onRefresh: cubit.load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GradientHeroCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Expanded(child: Text('CREDIT BALANCE', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 0.5))),
                  if (b['status'] == 'suspended') const StatusBadge(label: 'Suspended', tone: BadgeTone.due),
                ]),
                const SizedBox(height: 8),
                Text('${b['balance'] ?? 0}', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                Text('${b['usedThisMonth'] ?? 0} used this month · ${b['messagesDelivered'] ?? 0} messages delivered', style: const TextStyle(color: Colors.white70, fontSize: 13)),
              ],
            ),
          ),
          if (lowBalance)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: c.warnSoft, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
                child: Text('Low balance — recharge soon to avoid interrupted WhatsApp sends.', style: TextStyle(color: c.warn, fontSize: 13)),
              ),
            ),
          const SizedBox(height: 20),
          Text('Recharge packages', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (state.packages.isEmpty)
            const EmptyRow('No packages available.')
          else
            ...state.packages.map((p) {
              final m = (p as Map).cast<String, dynamic>();
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('${m['credits']} credits', style: TextStyle(color: c.muted, fontSize: 12.5)),
                      ],
                    ),
                  ),
                  Text(inr(((m['price'] ?? 0) as num) / 100), style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: state.recharging ? null : () => _recharge(context, m['_id'].toString()),
                    child: const Text('Recharge'),
                  ),
                ]),
              );
            }),
        ],
      ),
    );
  }

  Widget _transactions(RepwiseColorSet c, WalletState state) {
    final items = state.transactions;
    return RefreshIndicator(
      onRefresh: () => context.read<WalletCubit>().load(),
      child: items.isEmpty
          ? const Center(child: EmptyRow('No transactions yet.'))
          : ListView.builder(
              controller: _txnScroll,
              padding: const EdgeInsets.all(16),
              itemCount: items.length + (state.hasMoreTransactions ? 1 : 0),
              itemBuilder: (context, i) {
                if (i >= items.length) {
                  return const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
                }
                final m = (items[i] as Map).cast<String, dynamic>();
                final type = m['type']?.toString() ?? '';
                final isCredit = _creditTypes.contains(type);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                  child: ListTile(
                    title: Text(type.replaceAll('_', ' '), style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${m['description'] ?? ''} · ${formatDate(m['createdAt'] as String?)}'),
                    trailing: Text(
                      '${isCredit ? '+' : '−'}${m['credits'] ?? 0}',
                      style: TextStyle(fontWeight: FontWeight.w800, color: isCredit ? c.ok : c.danger),
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _messages(RepwiseColorSet c, WalletState state) {
    final items = state.messages;
    return RefreshIndicator(
      onRefresh: () => context.read<WalletCubit>().load(),
      child: items.isEmpty
          ? const Center(child: EmptyRow('No messages yet.'))
          : ListView.builder(
              controller: _msgScroll,
              padding: const EdgeInsets.all(16),
              itemCount: items.length + (state.hasMoreMessages ? 1 : 0),
              itemBuilder: (context, i) {
                if (i >= items.length) {
                  return const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
                }
                final m = (items[i] as Map).cast<String, dynamic>();
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                  child: ListTile(
                    title: Text(m['templateName']?.toString() ?? m['kind']?.toString() ?? 'Message', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(formatDate(m['createdAt'] as String?)),
                    trailing: StatusBadge.fromStatus(m['status']?.toString() ?? ''),
                  ),
                );
              },
            ),
    );
  }
}
