import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';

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
/// admin.ts /automations, /automations/run, /messages.
class AutomationsScreen extends StatefulWidget {
  const AutomationsScreen({super.key});
  @override
  State<AutomationsScreen> createState() => _AutomationsScreenState();
}

class _AutomationsScreenState extends State<AutomationsScreen> {
  int _tab = 0;
  List<dynamic> _rules = [];
  bool _whatsappConnected = false;
  String? _error;
  bool _loading = true;
  bool _running = false;

  Future<void> _runNow() async {
    setState(() => _running = true);
    try {
      final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/automations/run');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Queued ${r['queued'] ?? 0} message(s)')));
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/automations');
      if (mounted) {
        setState(() {
          _rules = (r['rules'] as List?) ?? [];
          _whatsappConnected = r['whatsappConnected'] == true;
        });
      }
    } on ApiError catch (e) {
      if (!mounted) return;
      if (_rules.isEmpty) {
        setState(() => _error = e.message);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggle(Map<String, dynamic> rule, bool enabled) async {
    setState(() => rule['enabled'] = enabled);
    try {
      await StaffApiClient.instance.patch('/automations/${rule['key']}', {'enabled': enabled});
    } on ApiError catch (e) {
      setState(() => rule['enabled'] = !enabled);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading && _rules.isEmpty && _error == null) return const Center(child: CircularProgressIndicator());
    if (_error != null && _rules.isEmpty) return Center(child: Text(_error!, style: TextStyle(color: c.danger)));
    final sentToday = _rules.fold<int>(0, (s, r) => s + (((r as Map)['last30'] ?? 0) as int));
    return Scaffold(
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              heroTag: 'automations-fab',
              onPressed: _running ? null : _runNow,
              icon: _running ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.play_arrow),
              label: Text(_running ? 'Running…' : 'Run now'),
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
                        child: Text(_whatsappConnected ? 'Connected' : 'Not connected', style: const TextStyle(color: RepwiseColors.plum, fontWeight: FontWeight.w800, fontSize: 12)),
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
                        Text('${_rules.where((r) => (r as Map)['enabled'] == true).length}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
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
            0 => _RulesList(rules: _rules, onToggle: _toggle, onRefresh: _load),
            1 => const _OutboxTab(),
            _ => Center(child: Text('Message wording and templates are managed by Repwise.', style: TextStyle(color: c.muted), textAlign: TextAlign.center)),
          },
        ),
        ],
      ),
    );
  }
}

class _RulesList extends StatelessWidget {
  final List<dynamic> rules;
  final void Function(Map<String, dynamic>, bool) onToggle;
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
              trailing: Switch(value: enabled, onChanged: (v) => onToggle(m, v)),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _OutboxTab extends StatefulWidget {
  const _OutboxTab();
  @override
  State<_OutboxTab> createState() => _OutboxTabState();
}

class _OutboxTabState extends State<_OutboxTab> {
  List<dynamic> _items = [];
  String _status = 'ready';
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/messages', query: {'status': _status});
      if (mounted) setState(() => _items = (r['items'] as List?) ?? []);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _act(Map<String, dynamic> msg, String status) async {
    try {
      await StaffApiClient.instance.post('/messages/${msg['_id']}', {'status': status});
      _load();
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['ready', 'sent', 'failed', 'all'].map((s) {
                final selected = _status == s;
                return Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 8),
                  child: ChoiceChip(
                    label: Text(s),
                    selected: selected,
                    onSelected: (_) {
                      setState(() => _status = s);
                      _load();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(child: Text(_error!, style: TextStyle(color: c.danger)))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _items.isEmpty ? 1 : _items.length,
                        itemBuilder: (context, i) {
                          if (_items.isEmpty) return const EmptyRow('Nothing here.');
                          final m = (_items[i] as Map).cast<String, dynamic>();
                          final link = m['link']?.toString();
                          return ListTile(
                            title: Text(m['to']?.toString() ?? ''),
                            subtitle: Text(m['body']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                            trailing: m['status'] == 'ready'
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (link != null) IconButton(icon: const Icon(Icons.open_in_new), onPressed: () => launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication)),
                                      IconButton(icon: const Icon(Icons.check), onPressed: () => _act(m, 'sent')),
                                      IconButton(icon: const Icon(Icons.close), onPressed: () => _act(m, 'skipped')),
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
  }
}
