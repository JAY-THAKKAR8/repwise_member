import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';

const reportTypes = {
  'visits': 'Check-in / check-out register',
  'members': 'All members',
  'expiring': 'Plans ending',
  'dues': 'Pending dues',
  'payments': 'Payments received',
  'invoices': 'GST invoice ledger',
  'leads': 'Enquiries',
  'expenses': 'Expenses',
  'summary': 'Business summary by day',
};

/// Downloadable reports picker (reports.ts GET /reports/:type). Preview comes
/// back as JSON ({columns, rows}); "Download Excel" fetches the server's own
/// .xlsx bytes and saves them locally — no client-side spreadsheet generation.
class ExportScreen extends StatefulWidget {
  const ExportScreen({super.key});
  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  String? _type;
  Map<String, dynamic>? _preview;
  String? _error;
  bool _loading = false;
  bool _downloading = false;

  Future<void> _preview_(String type) async {
    setState(() {
      _type = type;
      _loading = true;
      _error = null;
      _preview = null;
    });
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/reports/$type');
      if (mounted) setState(() => _preview = r);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _downloadExcel() async {
    if (_type == null) return;
    setState(() => _downloading = true);
    try {
      final bytes = await StaffApiClient.instance.getBytes('/reports/$_type', query: {'format': 'xlsx'});
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$_type-${DateTime.now().millisecondsSinceEpoch}.xlsx');
      await file.writeAsBytes(bytes);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved to ${file.path}')));
      }
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(title: const Text('Export reports')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: reportTypes.entries.map((e) => ChoiceChip(label: Text(e.value), selected: _type == e.key, onSelected: (_) => _preview_(e.key))).toList(),
            ),
          ),
          const Divider(height: 1),
          if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Text(_error!, style: TextStyle(color: c.danger))),
          if (_preview != null) ...[
            Padding(
              padding: const EdgeInsets.all(12),
              child: ElevatedButton.icon(
                onPressed: _downloading ? null : _downloadExcel,
                icon: const Icon(Icons.file_download_outlined),
                label: Text(_downloading ? 'Downloading…' : 'Download Excel'),
              ),
            ),
            Expanded(child: _previewTable(_preview!)),
          ],
        ],
      ),
    );
  }

  Widget _previewTable(Map<String, dynamic> data) {
    final columns = (data['columns'] as List?) ?? [];
    final rows = (data['rows'] as List?) ?? [];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: columns.map((c) => DataColumn(label: Text((c as Map)['label']?.toString() ?? ''))).toList(),
        rows: rows.take(100).map((r) {
          final row = (r as Map).cast<String, dynamic>();
          return DataRow(cells: columns.map((c) => DataCell(Text(row[(c as Map)['key']]?.toString() ?? ''))).toList());
        }).toList(),
      ),
    );
  }
}
