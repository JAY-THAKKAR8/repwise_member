import 'package:flutter/material.dart';
import '../api_client.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic>? _data;
  List<dynamic> _recentAttendance = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final me = await ApiClient.instance.get<Map<String, dynamic>>('/me');
      final att = await ApiClient.instance.get<Map<String, dynamic>>('/attendance', query: {'page': 1, 'limit': 5});
      if (!mounted) return;
      setState(() {
        _data = me;
        _recentAttendance = att['attendance'] ?? [];
        _error = null;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_data == null) {
      return Scaffold(body: _error != null ? Center(child: ErrorBanner(_error!)) : const Center(child: CircularProgressIndicator()));
    }
    final member = _data!['member'] as Map<String, dynamic>;
    final gym = _data!['gym'] as Map<String, dynamic>?;
    final trainer = _data!['trainer'] as Map<String, dynamic>?;
    final weekVisits = _data!['weekVisits'] ?? 0;
    final current = member['current'] as Map<String, dynamic>? ?? {};
    final daysLeft = member['daysLeft'];
    final due = (member['due'] ?? 0) as num;
    final firstName = (member['name'] as String? ?? '').split(' ').first;

    return PortalScaffold(
      title: 'Hi, $firstName',
      subtitle: 'Member code ${member['code']}${gym != null ? ' · ${gym['name']}' : ''}',
      onRefresh: _load,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PanelHeader(title: 'Your plan'),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(current['planName'] ?? 'No plan yet', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                            if (current['end'] != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '${current['status'] == 'upcoming' ? 'Starts' : 'Valid till'} ${formatDate(current['end'])}',
                                  style: const TextStyle(color: RepwiseColors.muted, fontSize: 13),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (current['status'] != null) StatusBadge.fromStatus(current['status']),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _statTile('Days left', daysLeft != null && daysLeft >= 0 ? '$daysLeft' : '—')),
              const SizedBox(width: 8),
              Expanded(child: _statTile('Visits', '$weekVisits', caption: 'this week')),
              const SizedBox(width: 8),
              Expanded(
                child: _statTile(
                  'Dues',
                  due > 0 ? inr(due) : '₹0',
                  danger: due > 0,
                ),
              ),
            ],
          ),
          if (trainer != null)
            Panel(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    const Icon(Icons.fitness_center, color: RepwiseColors.accent, size: 18),
                    const SizedBox(width: 10),
                    Expanded(child: Text.rich(TextSpan(text: 'Your trainer: ', style: const TextStyle(fontSize: 14), children: [TextSpan(text: trainer['name'], style: const TextStyle(fontWeight: FontWeight.w700))]))),
                  ],
                ),
              ),
            ),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PanelHeader(title: 'Recent check-ins'),
                if (_recentAttendance.isEmpty)
                  const EmptyRow('No check-ins yet.')
                else
                  Column(
                    children: _recentAttendance.map<Widget>((a) {
                      final allowed = a['result'] == 'allowed';
                      return ListTile(
                        leading: const Icon(Icons.event_available_outlined, color: RepwiseColors.muted, size: 20),
                        title: Text('${formatDate(a['at'])} · ${formatTime(a['at'])}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        subtitle: !allowed ? Text(a['reason'] ?? '', style: const TextStyle(color: RepwiseColors.danger, fontSize: 12.5)) : null,
                        trailing: StatusBadge.fromStatus(allowed ? 'active' : 'blocked'),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statTile(String label, String value, {String? caption, bool danger = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: danger ? RepwiseColors.dangerSoft : RepwiseColors.surface2,
        borderRadius: BorderRadius.circular(RepwiseRadius.md),
        border: danger ? Border.all(color: RepwiseColors.danger.withValues(alpha: 0.3)) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: const TextStyle(fontSize: 10.5, color: RepwiseColors.muted, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: danger ? RepwiseColors.danger : RepwiseColors.ink)),
          if (caption != null) Text(caption, style: const TextStyle(fontSize: 10.5, color: RepwiseColors.muted)),
        ],
      ),
    );
  }
}
