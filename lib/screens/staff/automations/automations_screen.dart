import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'automations_cubit.dart';
import 'automations_repository.dart';
import 'outbox_cubit.dart';

const _ruleIcons = {
  'welcome-invoice': Icons.person_add_alt_1,
  'renew-invoice': Icons.autorenew,
  'renewal-7': Icons.autorenew,
  'renewal-3': Icons.autorenew,
  'renewal-0': Icons.autorenew,
  'expired-3': Icons.event_busy,
  'dues': Icons.currency_rupee,
  'inactive-7': Icons.restore,
  'birthday': Icons.cake_outlined,
};

/// Automations — mirrors the mockup: header, a dark "WhatsApp Business API"
/// hero with a connected pill, PillTabs (Auto-sends/Outbox/Templates), rule
/// rows with an icon chip + toggle. Message wording/templates are Repwise's
/// own platform-level config, not editable here (matches the web). Backed by
/// admin.ts /automations, /automations/run, /messages. Bloc/Cubit-converted.
class AutomationsScreen extends StatelessWidget {
  const AutomationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AutomationsCubit(const AutomationsRepository())..load(),
      child: const _AutomationsView(),
    );
  }
}

class _AutomationsView extends StatefulWidget {
  const _AutomationsView();
  @override
  State<_AutomationsView> createState() => _AutomationsViewState();
}

class _AutomationsViewState extends State<_AutomationsView> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<AutomationsCubit, AutomationsState>(
      listenWhen: (prev, next) => (prev.snackbarError != next.snackbarError && next.snackbarError != null) || (prev.toast != next.toast && next.toast != null),
      listener: (context, state) {
        final cubit = context.read<AutomationsCubit>();
        if (state.snackbarError != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
          cubit.clearSnackbarError();
        }
        if (state.toast != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.toast!)));
          cubit.clearToast();
        }
      },
      builder: (context, state) {
        final cubit = context.read<AutomationsCubit>();
        if (state.loading && state.rules.isEmpty && state.error == null) return const Center(child: CircularProgressIndicator());
        if (state.error != null && state.rules.isEmpty) return Center(child: Text(state.error!, style: TextStyle(color: c.danger)));
        final sentToday = state.rules.fold<int>(0, (s, r) => s + (((r as Map)['last30'] ?? 0) as int));
        return Scaffold(
          floatingActionButton: _tab == 0
              ? FloatingActionButton.extended(
                  heroTag: 'automations-fab',
                  onPressed: state.running ? null : cubit.runNow,
                  icon: state.running ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.play_arrow),
                  label: Text(state.running ? 'Running…' : 'Run now'),
                )
              : null,
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Automations', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                    Text('Messages that send themselves', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 16),
                    GradientHeroCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const Expanded(child: Text('WHATSAPP BUSINESS API', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 0.5))),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(color: RepwiseColors.lime, borderRadius: BorderRadius.circular(999)),
                              child: Text(state.whatsappConnected ? 'Connected' : 'Not connected', style: const TextStyle(color: RepwiseColors.plum, fontWeight: FontWeight.w800, fontSize: 12)),
                            ),
                          ]),
                          const SizedBox(height: 10),
                          Row(children: [
                            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('$sentToday', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
                              const Text('sent recently', style: TextStyle(color: Colors.white70, fontSize: 12)),
                            ]),
                            const SizedBox(width: 28),
                            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${state.rules.where((r) => (r as Map)['enabled'] == true).length}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
                              const Text('rules active', style: TextStyle(color: Colors.white70, fontSize: 12)),
                            ]),
                          ]),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    PillTabs(labels: const ['Auto-sends', 'Outbox', 'Templates'], selected: _tab, onChanged: (i) => setState(() => _tab = i)),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
              Expanded(
                child: switch (_tab) {
                  0 => _RulesList(rules: state.rules, onToggle: cubit.toggleRule, onRefresh: cubit.load),
                  1 => const _OutboxTab(),
                  _ => Center(child: Text('Message wording and templates are managed by Repwise.', style: TextStyle(color: c.muted), textAlign: TextAlign.center)),
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RulesList extends StatelessWidget {
  final List<dynamic> rules;
  final void Function(String key, bool enabled) onToggle;
  final Future<void> Function() onRefresh;
  const _RulesList({required this.rules, required this.onToggle, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: rules.map((r) {
          final m = (r as Map).cast<String, dynamic>();
          final enabled = m['enabled'] == true;
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
            child: ListTile(
              leading: Container(width: 40, height: 40, decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(RepwiseRadius.sm)), child: Icon(_ruleIcons[m['key']] ?? Icons.bolt_outlined, color: c.accent, size: 18)),
              title: Text(m['title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m['description']?.toString() ?? '', style: TextStyle(color: c.muted, fontSize: 12)),
                    Text(enabled ? '${m['sent30'] ?? 0} sent / ${m['last30'] ?? 0} in last 30 days' : 'Off', style: TextStyle(color: c.accent, fontWeight: FontWeight.w700, fontSize: 12)),
                  ],
                ),
              ),
              isThreeLine: true,
              trailing: Switch(value: enabled, onChanged: (v) => onToggle(m['key'].toString(), v)),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _OutboxTab extends StatelessWidget {
  const _OutboxTab();

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => OutboxCubit(const AutomationsRepository())..load(),
      child: const _OutboxView(),
    );
  }
}

class _OutboxView extends StatelessWidget {
  const _OutboxView();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<OutboxCubit, OutboxState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<OutboxCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<OutboxCubit>();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: ['ready', 'sent', 'failed', 'all'].map((s) {
                    final selected = state.status == s;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8, bottom: 8),
                      child: ChoiceChip(label: Text(s), selected: selected, onSelected: (_) => cubit.setStatus(s)),
                    );
                  }).toList(),
                ),
              ),
            ),
            Expanded(
              child: state.loading
                  ? const Center(child: CircularProgressIndicator())
                  : state.error != null
                      ? Center(child: Text(state.error!, style: TextStyle(color: c.danger)))
                      : RefreshIndicator(
                          onRefresh: cubit.load,
                          child: ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: state.items.isEmpty ? 1 : state.items.length,
                            itemBuilder: (context, i) {
                              if (state.items.isEmpty) return const EmptyRow('Nothing here.');
                              final m = (state.items[i] as Map).cast<String, dynamic>();
                              final link = m['link']?.toString();
                              return ListTile(
                                title: Text(m['to']?.toString() ?? ''),
                                subtitle: Text(m['body']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                                trailing: m['status'] == 'ready'
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (link != null) IconButton(icon: const Icon(Icons.open_in_new), onPressed: () => launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication)),
                                          IconButton(icon: const Icon(Icons.check), onPressed: () => cubit.act(m['_id'].toString(), 'sent')),
                                          IconButton(icon: const Icon(Icons.close), onPressed: () => cubit.act(m['_id'].toString(), 'skipped')),
                                        ],
                                      )
                                    : Text(m['status']?.toString() ?? ''),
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
