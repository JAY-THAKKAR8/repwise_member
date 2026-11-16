import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';

/// Read-only audit trail (admin.ts /audit, audit.read perm).
class AuditTab extends StatefulWidget {
  const AuditTab({super.key});
  @override
  State<AuditTab> createState() => _AuditTabState();
}

class _AuditTabState extends State<AuditTab> {
  List<dynamic> _items = [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/audit');
      if (mounted) setState(() => _items = (r['items'] as List?) ?? []);
    } on ApiError catch (e) {
      if (!mounted) return;
      if (_items.isEmpty) {
        setState(() => _error = e.message);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading && _items.isEmpty && _error == null) return const Center(child: CircularProgressIndicator());
    if (_error != null && _items.isEmpty) return Center(child: Text(_error!, style: TextStyle(color: c.danger)));
    return Column(
      children: [
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView.builder(
              itemCount: _items.isEmpty ? 1 : _items.length,
              itemBuilder: (context, i) {
                if (_items.isEmpty) return const EmptyRow('No audit activity yet.');
                final m = (_items[i] as Map).cast<String, dynamic>();
                return ListTile(
                  title: Text(m['summary']?.toString() ?? m['action']?.toString() ?? ''),
                  subtitle: Text('${m['actorName'] ?? ''} · ${formatDate(m['createdAt'] as String?)} ${formatTime(m['createdAt'] as String?)}'),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
