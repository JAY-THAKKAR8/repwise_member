import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import 'leads_screen.dart' show leadStages, leadStageLabels;

/// Notes timeline + stage/follow-up editing + referral reward (PATCH /leads/:id,
/// POST /leads/:id/referral-reward, DELETE /leads/:id).
class LeadDetailSheet extends StatefulWidget {
  final Map<String, dynamic> lead;
  const LeadDetailSheet({super.key, required this.lead});
  @override
  State<LeadDetailSheet> createState() => _LeadDetailSheetState();
}

class _LeadDetailSheetState extends State<LeadDetailSheet> {
  late Map<String, dynamic> _lead = widget.lead;
  final _noteCtrl = TextEditingController();
  bool _changed = false;

  Future<void> _patch(Map<String, dynamic> body) async {
    try {
      final r = await StaffApiClient.instance.patch<Map<String, dynamic>>('/leads/${_lead['_id']}', body);
      setState(() {
        _lead = (r['lead'] as Map).cast<String, dynamic>();
        _changed = true;
      });
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _addNote() async {
    if (_noteCtrl.text.trim().isEmpty) return;
    await _patch({'note': _noteCtrl.text.trim()});
    _noteCtrl.clear();
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete lead?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await StaffApiClient.instance.delete('/leads/${_lead['_id']}');
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final notes = (_lead['notes'] as List?) ?? [];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_lead['name']?.toString() ?? ''),
          actions: [if (_lead['stage'] != 'won') IconButton(icon: const Icon(Icons.delete_outline), onPressed: _delete)],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(phoneIN((_lead['phone'] ?? '').toString()), style: TextStyle(color: c.muted)),
            const SizedBox(height: 16),
            if (_lead['stage'] != 'won')
              DropdownButtonFormField<String>(
                initialValue: _lead['stage']?.toString(),
                decoration: const InputDecoration(labelText: 'Stage'),
                items: leadStages.where((s) => s != 'won').map((s) => DropdownMenuItem(value: s, child: Text(leadStageLabels[s]!))).toList(),
                onChanged: (v) {
                  if (v != null) _patch({'stage': v});
                },
              ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: (_lead['followUpOn'] ?? '').toString(),
              decoration: const InputDecoration(labelText: 'Follow-up date (YYYY-MM-DD)'),
              onFieldSubmitted: (v) => _patch({'followUpOn': v}),
            ),
            if (_lead['referredBy'] != null) ...[
              const Divider(height: 24),
              Text('Referred by ${(_lead['referredBy'] as Map)['name'] ?? ''}', style: TextStyle(color: c.muted)),
              if (_lead['stage'] == 'won' && _lead['referralRewardGiven'] != true)
                TextButton(
                  onPressed: () async {
                    final noteCtrl = TextEditingController();
                    final note = await showDialog<String>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Record referral reward'),
                        content: TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: 'What was given')),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                          TextButton(onPressed: () => Navigator.pop(context, noteCtrl.text.trim()), child: const Text('Save')),
                        ],
                      ),
                    );
                    if (note != null && note.length >= 2) {
                      try {
                        final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/leads/${_lead['_id']}/referral-reward', {'note': note});
                        setState(() {
                          _lead = (r['lead'] as Map).cast<String, dynamic>();
                          _changed = true;
                        });
                      } on ApiError catch (e) {
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                      }
                    }
                  },
                  child: const Text('Record referral reward'),
                ),
            ],
            const Divider(height: 24),
            Text('Notes', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ...notes.map((n) {
              final note = (n as Map).cast<String, dynamic>();
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('${note['text']} — ${note['by']}, ${formatDate(note['at'] as String?)}', style: TextStyle(fontSize: 13, color: c.ink2)),
              );
            }),
            Row(
              children: [
                Expanded(child: TextField(controller: _noteCtrl, decoration: const InputDecoration(labelText: 'Add note'))),
                IconButton(icon: const Icon(Icons.send), onPressed: _addNote),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
