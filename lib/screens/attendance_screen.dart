import 'package:flutter/material.dart';
import '../api_client.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';

const _limit = 15;

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});
  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  int _page = 1;
  List<dynamic>? _rows;
  int _total = 0;
  int _monthVisits = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await ApiClient.instance.get<Map<String, dynamic>>('/attendance', query: {'page': _page, 'limit': _limit});
      if (!mounted) return;
      setState(() {
        _rows = res['attendance'] ?? [];
        _total = res['total'] ?? 0;
        _monthVisits = res['monthVisits'] ?? 0;
        _error = null;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  void _goPage(int p) {
    setState(() {
      _page = p;
      _rows = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final totalPages = _total > 0 ? (_total / _limit).ceil().clamp(1, 999999) : 1;
    return PortalScaffold(
      title: 'Visit history',
      subtitle: 'Every check-in recorded at the kiosk or desk.',
      onRefresh: () => _load(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_error != null) ErrorBanner(_error!),
          if (_rows != null)
            Container(
              margin: const EdgeInsets.only(top: 16),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: RepwiseColors.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: RepwiseColors.line)),
              child: Text.rich(TextSpan(text: 'Visits this month: ', style: const TextStyle(fontSize: 13, color: RepwiseColors.muted), children: [TextSpan(text: '$_monthVisits', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: RepwiseColors.ink))])),
            ),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PanelHeader(title: 'History'),
                if (_rows == null)
                  const CenteredSpinner()
                else if (_rows!.isEmpty)
                  const EmptyRow('No check-ins yet.')
                else
                  Column(
                    children: _rows!.map<Widget>((a) {
                      final allowed = a['result'] == 'allowed';
                      return ListTile(
                        leading: const Icon(Icons.event_available_outlined, color: RepwiseColors.muted, size: 20),
                        title: Text('${formatDate(a['at'])} · ${formatTime(a['at'])}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        subtitle: !allowed
                            ? Text(a['reason'] ?? '', style: const TextStyle(color: RepwiseColors.danger, fontSize: 12.5))
                            : (a['outAt'] != null ? Text('Out at ${formatTime(a['outAt'])}', style: const TextStyle(fontSize: 12.5, color: RepwiseColors.muted)) : null),
                        trailing: StatusBadge.fromStatus(allowed ? 'active' : 'blocked'),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
          if (_rows != null && totalPages > 1)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OutlinedButton.icon(onPressed: _page > 1 ? () => _goPage(_page - 1) : null, icon: const Icon(Icons.chevron_left, size: 18), label: const Text('Newer')),
                  Text('Page $_page of $totalPages', style: const TextStyle(fontSize: 13, color: RepwiseColors.muted)),
                  OutlinedButton.icon(onPressed: _page < totalPages ? () => _goPage(_page + 1) : null, icon: const Icon(Icons.chevron_right, size: 18), label: const Text('Older')),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
