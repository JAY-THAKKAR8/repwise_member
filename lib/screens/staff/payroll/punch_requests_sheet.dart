import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'payroll_admin_repository.dart';

/// Staff self-reported attendance corrections awaiting approval — approve
/// applies requestedStatus to that day's attendance; reject just closes it.
class PunchRequestsSheet extends StatefulWidget {
  const PunchRequestsSheet({super.key});
  @override
  State<PunchRequestsSheet> createState() => _PunchRequestsSheetState();
}

class _PunchRequestsSheetState extends State<PunchRequestsSheet> {
  final _repo = const PayrollAdminRepository();
  List<dynamic> _items = [];
  bool _loading = true;
  String? _loadError;
  final Set<String> _busyIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await _repo.fetchPunchRequests();
      if (mounted) setState(() {
        _items = items;
        _loading = false;
      });
    } on ApiError catch (e) {
      if (mounted) setState(() {
        _loadError = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _approve(String id) async {
    setState(() => _busyIds.add(id));
    try {
      await _repo.approveRequest(id);
      await _load();
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busyIds.remove(id));
    }
  }

  Future<void> _reject(String id) async {
    setState(() => _busyIds.add(id));
    try {
      await _repo.rejectRequest(id);
      await _load();
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busyIds.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Staff requests', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            SizedBox(
              height: 400,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _loadError != null
                      ? Center(child: Text(_loadError!, style: TextStyle(color: c.danger)))
                      : _items.isEmpty
                          ? const EmptyRow('No pending requests.')
                          : ListView(
                          children: _items.map((e) {
                            final m = (e as Map).cast<String, dynamic>();
                            final id = m['_id'].toString();
                            final busy = _busyIds.contains(id);
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(m['userName']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                                  Text('${formatDate(m['date'] as String?)} · requesting "${m['requestedStatus']}"', style: TextStyle(color: c.muted, fontSize: 12.5)),
                                  if ((m['reason'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(m['reason'].toString(), style: const TextStyle(fontSize: 13))),
                                  const SizedBox(height: 8),
                                  Row(children: [
                                    TextButton(onPressed: busy ? null : () => _reject(id), child: const Text('Reject')),
                                    const SizedBox(width: 8),
                                    ElevatedButton(onPressed: busy ? null : () => _approve(id), child: const Text('Approve')),
                                  ]),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
