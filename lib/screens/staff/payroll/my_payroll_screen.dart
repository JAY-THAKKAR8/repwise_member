import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'my_payroll_cubit.dart';
import 'my_payroll_repository.dart';

const _monthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

String _periodLabel(String period) {
  final parts = period.split('-');
  final m = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 1;
  return '${_monthNames[(m - 1).clamp(0, 11)]} ${parts.first}';
}

/// Self-service "My payday": punch in/out, this month's attendance, and this
/// month's payslip breakdown. Mirrors web's my-payslips page plus the staff
/// attendance punch clock every role needs (not just payroll.read holders —
/// punch-in/out has no permission gate server-side either).
class MyPayrollScreen extends StatelessWidget {
  const MyPayrollScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MyPayrollCubit(const MyPayrollRepository())..load(),
      child: const _MyPayrollView(),
    );
  }
}

class _MyPayrollView extends StatelessWidget {
  const _MyPayrollView();

  Future<void> _pickPeriod(BuildContext context) async {
    final cubit = context.read<MyPayrollCubit>();
    final now = DateTime.now();
    final options = List.generate(12, (i) => DateTime(now.year, now.month - i));
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: options.map((m) {
            final p = '${m.year.toString().padLeft(4, '0')}-${m.month.toString().padLeft(2, '0')}';
            return ListTile(title: Text(_periodLabel(p)), onTap: () => Navigator.pop(ctx, p));
          }).toList(),
        ),
      ),
    );
    if (picked != null) cubit.setPeriod(picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<MyPayrollCubit, MyPayrollState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<MyPayrollCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<MyPayrollCubit>();
        if (state.loading && state.firstLoad) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        if (state.error != null && state.firstLoad) return Scaffold(body: Center(child: Text(state.error!, style: TextStyle(color: c.danger))));
        final slip = state.slip ?? {};
        return Scaffold(
          appBar: AppBar(
            title: const Text('My payday'),
            actions: [TextButton(onPressed: () => _pickPeriod(context), child: Text(_periodLabel(state.period), style: const TextStyle(color: Colors.white)))],
          ),
          body: Column(
            children: [
              if (state.loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: cubit.load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _punchCard(context, c, state, cubit),
                      const SizedBox(height: 16),
                      _payslipCard(c, slip),
                      const SizedBox(height: 16),
                      Text('Attendance this period', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      if (state.attendance.isEmpty)
                        const EmptyRow('No attendance recorded yet.')
                      else
                        ...state.attendance.map((e) {
                          final m = (e as Map).cast<String, dynamic>();
                          final status = m['status']?.toString() ?? '';
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                            child: ListTile(
                              title: Text(formatDate(m['date'] as String?)),
                              subtitle: Text(m['checkIn'] != null ? '${formatTime(m['checkIn'] as String?)}${m['checkOut'] != null ? ' – ${formatTime(m['checkOut'] as String?)}' : ''}' : '—'),
                              trailing: StatusBadge.fromStatus(status),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _punchCard(BuildContext context, RepwiseColorSet c, MyPayrollState state, MyPayrollCubit cubit) {
    final canPunchIn = !state.checkedInToday;
    final canPunchOut = state.checkedInToday && !state.checkedOutToday;
    return GradientHeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('TODAY', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 0.5)),
          const SizedBox(height: 8),
          Text(
            state.checkedOutToday
                ? 'Punched out at ${formatTime((state.today?['checkOut'])?.toString())}'
                : state.checkedInToday
                    ? 'Punched in at ${formatTime((state.today?['checkIn'])?.toString())}'
                    : 'Not punched in yet',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: RepwiseColors.lime, foregroundColor: RepwiseColors.plum, minimumSize: const Size(0, 44)),
                onPressed: (!canPunchIn || state.punching) ? null : cubit.punchIn,
                child: state.punching && canPunchIn ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Punch in'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54), minimumSize: const Size(0, 44)),
                onPressed: (!canPunchOut || state.punching) ? null : cubit.punchOut,
                child: state.punching && canPunchOut ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Punch out'),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _payslipCard(RepwiseColorSet c, Map<String, dynamic> slip) {
    if (slip.isEmpty) return const SizedBox.shrink();
    final net = ((slip['netPayable'] ?? 0) as num) / 100;
    final base = ((slip['baseSalary'] ?? 0) as num) / 100;
    final deduction = ((slip['deduction'] ?? 0) as num) / 100;
    final status = slip['status']?.toString() ?? 'not_generated';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Expanded(child: Text('This period’s payslip', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
            StatusBadge(label: status == 'not_generated' ? 'Not finalized' : status, tone: status == 'paid' ? BadgeTone.active : BadgeTone.due),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _statLine(c, 'Base salary', inr(base))),
            Expanded(child: _statLine(c, 'Deductions', '− ${inr(deduction)}')),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _statLine(c, 'Present', '${slip['presentDays'] ?? 0} / ${slip['workingDays'] ?? 0}')),
            Expanded(child: _statLine(c, 'Leave', '${slip['leaveDays'] ?? 0}')),
          ]),
          const Divider(height: 24),
          Row(children: [
            Text('Net payable', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
            const Spacer(),
            Text(inr(net), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          ]),
        ],
      ),
    );
  }

  Widget _statLine(RepwiseColorSet c, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: c.muted, fontSize: 12)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    );
  }
}
