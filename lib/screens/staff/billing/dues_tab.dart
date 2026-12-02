import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../format.dart';
import '../../../theme.dart';
import 'dues_cubit.dart';
import 'dues_repository.dart';
import 'record_payment_screen.dart';

/// Members with an outstanding balance (billing.ts GET /billing/dues) —
/// infinite-scroll paginated. Bloc/Cubit-converted.
class DuesTab extends StatelessWidget {
  const DuesTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => DuesCubit(const DuesRepository())..load(),
      child: const _DuesView(),
    );
  }
}

class _DuesView extends StatefulWidget {
  const _DuesView();
  @override
  State<_DuesView> createState() => _DuesViewState();
}

class _DuesViewState extends State<_DuesView> {
  final _scroll = ScrollController();
  String? _sendingId;

  Future<void> _remind(Map<String, dynamic> member) async {
    final id = member['_id'].toString();
    setState(() => _sendingId = id);
    try {
      final link = await context.read<DuesCubit>().buildReminderLink(member);
      if (link != null) await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
    } finally {
      if (mounted) setState(() => _sendingId = null);
    }
  }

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
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) context.read<DuesCubit>().loadMore();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<DuesCubit, DuesState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
      },
      builder: (context, state) {
        final cubit = context.read<DuesCubit>();
        if (state.loading && state.firstLoad) return const Center(child: CircularProgressIndicator());
        if (state.error != null && state.firstLoad) return Center(child: Text(state.error!, style: TextStyle(color: c.danger)));
        return Column(
          children: [
            if (state.loading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: RefreshIndicator(
                onRefresh: cubit.load,
                child: ListView.builder(
                  controller: _scroll,
                  itemCount: state.items.length + 1 + (state.hasMore ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i == 0) {
                      return Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          state.items.isEmpty ? 'No outstanding dues.' : '${inr(state.totalDue / 100)} outstanding across ${state.count} member${state.count == 1 ? '' : 's'}',
                          style: TextStyle(color: c.muted, fontSize: 14),
                        ),
                      );
                    }
                    final idx = i - 1;
                    if (idx >= state.items.length) {
                      return const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
                    }
                    final m = (state.items[idx] as Map).cast<String, dynamic>();
                    final id = (m['_id'] ?? '').toString();
                    return ListTile(
                      title: Text((m['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      subtitle: Text(phoneIN((m['phone'] ?? '').toString()), style: const TextStyle(fontSize: 13)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(inr(((m['due'] ?? 0) as num) / 100), style: TextStyle(color: c.danger, fontWeight: FontWeight.w700, fontSize: 15)),
                          if ((m['phone'] ?? '').toString().isNotEmpty)
                            _sendingId == id
                                ? const Padding(padding: EdgeInsets.all(8), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
                                : IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(Icons.chat_outlined, size: 18, color: c.ok),
                                    tooltip: 'WhatsApp reminder',
                                    onPressed: () => _remind(m),
                                  ),
                        ],
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => RecordPaymentScreen(memberId: (m['_id'] ?? '').toString(), memberName: (m['name'] ?? '').toString())),
                      ).then((changed) {
                        if (changed == true) cubit.load();
                      }),
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
