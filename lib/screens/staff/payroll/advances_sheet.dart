import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import 'payroll_admin_repository.dart';

/// Staff salary advances — give one, see active/settled ones (recovered
/// automatically from a future slip via SlipPreviewSheet's generate step).
class AdvancesSheet extends StatefulWidget {
  final List<dynamic> staff; // [{userId, name, ...}] from the payroll summary, for the picker
  const AdvancesSheet({super.key, required this.staff});
  @override
  State<AdvancesSheet> createState() => _AdvancesSheetState();
}

class _AdvancesSheetState extends State<AdvancesSheet> {
  final _repo = const PayrollAdminRepository();
  final _amountCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  String? _selectedUserId;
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
      final items = await _repo.fetchAdvances();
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
    final amount = num.tryParse(_amountCtrl.text) ?? 0;
    if (_selectedUserId == null || amount <= 0) return;
    setState(() => _adding = true);
    try {
      await _repo.addAdvance(userId: _selectedUserId!, amount: amount * 100, reason: _reasonCtrl.text.trim());
      _amountCtrl.clear();
      _reasonCtrl.clear();
      await _load();
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(left: 16, right: 16, top: 16, bottom: MediaQuery.of(context).viewInsets.bottom + 16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Staff advances', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _selectedUserId,
                decoration: const InputDecoration(labelText: 'Staff member'),
                items: widget.staff.map((s) {
                  final m = (s as Map).cast<String, dynamic>();
                  return DropdownMenuItem(value: m['userId'].toString(), child: Text(m['name']?.toString() ?? ''));
                }).toList(),
                onChanged: (v) => setState(() => _selectedUserId = v),
              ),
              const SizedBox(height: 10),
              TextField(controller: _amountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (₹)')),
              const SizedBox(height: 10),
              TextField(controller: _reasonCtrl, decoration: const InputDecoration(labelText: 'Reason (optional)')),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: _adding ? null : _add,
                child: _adding ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Give advance'),
              ),
              const Divider(height: 28),
              Text('Recent advances', style: TextStyle(color: c.muted, fontSize: 13)),
              const SizedBox(height: 8),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_loadError != null)
                Text(_loadError!, style: TextStyle(color: c.danger))
              else if (_items.isEmpty)
                const EmptyRow('No advances yet.')
              else
                ..._items.take(20).map((e) {
                  final m = (e as Map).cast<String, dynamic>();
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(m['userName']?.toString() ?? ''),
                    subtitle: Text('${inr(((m['amount'] ?? 0) as num) / 100)} given ${formatDate(m['givenOn'] as String?)}${(m['reason'] ?? '').toString().isNotEmpty ? ' · ${m['reason']}' : ''}'),
                    trailing: StatusBadge(label: '${inr(((m['remainingBalance'] ?? 0) as num) / 100)} left', tone: m['status'] == 'settled' ? BadgeTone.active : BadgeTone.due),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}
