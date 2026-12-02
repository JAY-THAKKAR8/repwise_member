import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'payroll_admin_repository.dart';

/// Gym holidays (excluded from working-day counts). apps/api/src/routes/payroll.ts.
class HolidaysSheet extends StatefulWidget {
  const HolidaysSheet({super.key});
  @override
  State<HolidaysSheet> createState() => _HolidaysSheetState();
}

class _HolidaysSheetState extends State<HolidaysSheet> {
  final _repo = const PayrollAdminRepository();
  final _nameCtrl = TextEditingController();
  DateTime _date = DateTime.now();
  List<dynamic> _items = [];
  bool _loading = true;
  bool _adding = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await _repo.fetchHolidays();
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

  Future<void> _add() async {
    if (_nameCtrl.text.trim().length < 2) return;
    setState(() => _adding = true);
    try {
      final iso = '${_date.year.toString().padLeft(4, '0')}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';
      await _repo.addHoliday(iso, _nameCtrl.text.trim());
      _nameCtrl.clear();
      await _load();
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _delete(String id) async {
    try {
      await _repo.deleteHoliday(id);
      _load();
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(left: 16, right: 16, top: 16, bottom: MediaQuery.of(context).viewInsets.bottom + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Holidays', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Row(children: [
              OutlinedButton(
                onPressed: () async {
                  final picked = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(DateTime.now().year + 2));
                  if (picked != null) setState(() => _date = picked);
                },
                child: Text(formatDate('${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}')),
              ),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: _nameCtrl, decoration: const InputDecoration(hintText: 'Holiday name', isDense: true))),
              IconButton(icon: const Icon(Icons.add), onPressed: _adding ? null : _add),
            ]),
            const SizedBox(height: 10),
            SizedBox(
              height: 320,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _loadError != null
                      ? Center(child: Text(_loadError!, style: TextStyle(color: c.danger)))
                      : _items.isEmpty
                          ? const EmptyRow('No holidays set.')
                          : ListView(
                          children: _items.map((e) {
                            final m = (e as Map).cast<String, dynamic>();
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(m['name']?.toString() ?? ''),
                              subtitle: Text(formatDate(m['date'] as String?)),
                              trailing: IconButton(icon: Icon(Icons.close, size: 18, color: c.danger), onPressed: () => _delete(m['_id'].toString())),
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
