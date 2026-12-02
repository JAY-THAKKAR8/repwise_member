import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import '../staff_session.dart';
import 'billing_cubit.dart';
import 'billing_repository.dart';

const _phaseLabels = {'trialing': 'Free trial', 'active': 'Active', 'grace': 'Grace period', 'expired': 'Expired', 'suspended': 'Suspended', 'cancelled': 'Cancelled'};

/// Gym's own Repwise subscription — status/trial/grace, payment history,
/// pay & renew. Mirrors web's settings/tabs/billing.tsx (subscription.ts).
/// Bloc/Cubit-converted.
class BillingTab extends StatelessWidget {
  const BillingTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => BillingCubit(const BillingRepository())..load(),
      child: const _BillingView(),
    );
  }
}

class _BillingView extends StatefulWidget {
  const _BillingView();
  @override
  State<_BillingView> createState() => _BillingViewState();
}

class _BillingViewState extends State<_BillingView> {
  int _months = 1;
  bool get _isOwner => StaffSession.instance.user?.role == 'owner';

  Future<void> _pay(BuildContext context) async {
    final cubit = context.read<BillingCubit>();
    await cubit.pay(_months);
    final url = cubit.state.paymentUrl;
    if (url != null) {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      cubit.clearPaymentUrl();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<BillingCubit, BillingState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<BillingCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<BillingCubit>();
        if (state.loading && state.firstLoad) return const Center(child: CircularProgressIndicator());
        if (state.error != null && state.firstLoad) return Center(child: Text(state.error!, style: TextStyle(color: c.danger)));
        final s = state.sub;
        return RefreshIndicator(
          onRefresh: cubit.load,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (state.loading) const Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator(minHeight: 2)),
              if (s == null)
                const EmptyRow('No subscription set up yet. Contact Repwise.')
              else ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Subscription', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      Text('${s['plan'] ?? 'No plan'} · ${s['branches'] ?? 0} branch${(s['branches'] ?? 0) == 1 ? '' : 'es'}', style: TextStyle(color: c.muted)),
                      const SizedBox(height: 14),
                      StatusBadge(label: _phaseLabels[s['phase']] ?? (s['phase']?.toString() ?? ''), tone: s['access'] == 'ok' ? BadgeTone.active : s['access'] == 'warning' ? BadgeTone.expiring : BadgeTone.due),
                      if (s['monthlyAmount'] != null) ...[
                        const SizedBox(height: 12),
                        Text('Monthly price', style: TextStyle(color: c.muted, fontSize: 13)),
                        Text(inr(((s['monthlyAmount'] ?? 0) as num) / 100), style: const TextStyle(fontWeight: FontWeight.w700)),
                      ],
                      if (s['endsAt'] != null) ...[
                        const SizedBox(height: 12),
                        Text('Renews / ends on', style: TextStyle(color: c.muted, fontSize: 13)),
                        Text(
                          '${formatDate(s['endsAt'] as String?)}${s['daysLeft'] != null ? (((s['daysLeft'] as num) >= 0) ? ' (${s['daysLeft']} days left)' : ' (overdue)') : ''}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                      if ((s['message'] ?? '').toString().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(color: s['access'] == 'readonly' ? c.dangerSoft : c.warnSoft, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
                          child: Text(s['message'].toString(), style: TextStyle(color: s['access'] == 'readonly' ? c.danger : c.warn, fontSize: 13)),
                        ),
                      ],
                      if (s['phase'] != 'suspended' && _isOwner) ...[
                        const Divider(height: 28),
                        Row(children: [
                          SizedBox(
                            width: 90,
                            child: TextFormField(
                              initialValue: '1',
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'Months'),
                              onChanged: (v) => _months = int.tryParse(v)?.clamp(1, 12) ?? 1,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: state.paying ? null : () => _pay(context),
                              child: state.paying ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Pay & renew'),
                            ),
                          ),
                        ]),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (_isOwner) ...[
                  Text('Payment history', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  if (state.payments.isEmpty)
                    const EmptyRow('No payments yet.')
                  else
                    ...state.payments.map((p) {
                      final m = (p as Map).cast<String, dynamic>();
                      final when = (m['paidAt'] ?? m['createdAt'])?.toString();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                        child: Row(children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m['description']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(
                                  '${inr(((m['amount'] ?? 0) as num) / 100)} · ${formatDate(when)} at ${formatTime(when)}${m['method'] != 'razorpay' ? ' · ${m['method']}' : ''}${m['invoiceNumber'] != null ? ' · Invoice ${m['invoiceNumber']}' : ''}',
                                  style: TextStyle(color: c.muted, fontSize: 12.5),
                                ),
                              ],
                            ),
                          ),
                          StatusBadge.fromStatus(m['status']?.toString() ?? ''),
                          if (m['status'] == 'pending') ...[
                            if (m['linkUrl'] != null)
                              IconButton(icon: const Icon(Icons.open_in_new, size: 18), onPressed: () => launchUrl(Uri.parse(m['linkUrl'].toString()), mode: LaunchMode.externalApplication)),
                            IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => cubit.cancelPayment(m['id'].toString())),
                          ],
                        ]),
                      );
                    }),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}
