import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import '../staff_session.dart';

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
  String? _from;
  String? _to;

  Future<void> _preview_(String type) async {
    setState(() {
      _type = type;
      _loading = true;
      _error = null;
      _preview = null;
    });
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/reports/$type', query: {if (_from != null) 'from': _from, if (_to != null) 'to': _to});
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
      final bytes = await StaffApiClient.instance.getBytes('/reports/$_type', query: {'format': 'xlsx', if (_from != null) 'from': _from, if (_to != null) 'to': _to});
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

  Future<void> _downloadPdf() async {
    if (_preview == null) return;
    final columns = (_preview!['columns'] as List?) ?? [];
    final rows = (_preview!['rows'] as List?) ?? [];
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        build: (context) => [
          pw.Text(reportTypes[_type] ?? _type ?? '', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: columns.map((c) => (c as Map)['label']?.toString() ?? '').toList(),
            data: rows.map((r) {
              final row = (r as Map).cast<String, dynamic>();
              return columns.map((c) => row[(c as Map)['key']]?.toString() ?? '').toList();
            }).toList(),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );
    await Printing.layoutPdf(onLayout: (format) async => doc.save());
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
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Row(
              children: [
                DateRangeButton(from: _from, to: _to, onChanged: (r) {
                  setState(() {
                    _from = r.from;
                    _to = r.to;
                  });
                  if (_type != null) _preview_(_type!);
                }),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(999), border: Border.all(color: c.line)),
                  child: ValueListenableBuilder(
                    valueListenable: StaffSession.instance.selectedBranchId,
                    builder: (context, selected, _) {
                      final label = StaffSession.instance.branches.where((b) => b.branchId == selected).map((b) => b.name).firstOrNull ?? 'All branches';
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.store_outlined, size: 14, color: c.muted),
                          const SizedBox(width: 4),
                          Text(label, style: TextStyle(color: c.muted, fontSize: 12, fontWeight: FontWeight.w600)),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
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
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: _downloading ? null : _downloadExcel,
                    icon: const Icon(Icons.file_download_outlined),
                    label: Text(_downloading ? 'Downloading…' : 'Download Excel'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _downloadPdf,
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('PDF'),
                  ),
                ],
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
