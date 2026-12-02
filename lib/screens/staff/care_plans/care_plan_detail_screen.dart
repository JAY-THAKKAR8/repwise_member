import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/api_error.dart';
import '../../../core/share_links.dart';
import '../../../theme.dart';
import 'assign_members_sheet.dart';
import 'care_plans_repository.dart';

/// A single diet/workout plan: free-text content editor, duplicate, delete,
/// and the member-assignment sheet. Backed by carePlans.ts GET/PATCH/DELETE
/// /:id, POST /:id/duplicate, PUT /:id/assign.
class CarePlanDetailScreen extends StatefulWidget {
  final String id;
  const CarePlanDetailScreen({super.key, required this.id});
  @override
  State<CarePlanDetailScreen> createState() => _CarePlanDetailScreenState();
}

class _CarePlanDetailScreenState extends State<CarePlanDetailScreen> {
  final _repo = const CarePlansRepository();
  final _nameCtrl = TextEditingController();
  final _contentCtrl = TextEditingController();
  Map<String, dynamic>? _plan;
  List<dynamic> _assigned = [];
  String? _error;
  bool _loading = true;
  bool _saving = false;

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
      final item = await _repo.fetchOne(widget.id);
      if (!mounted) return;
      setState(() {
        _plan = item;
        _assigned = (item['assigned'] as List?) ?? [];
        _nameCtrl.text = item['name']?.toString() ?? '';
        _contentCtrl.text = item['content']?.toString() ?? '';
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _repo.update(widget.id, name: _nameCtrl.text.trim(), content: _contentCtrl.text);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved')));
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _duplicate() async {
    try {
      await _repo.duplicate(widget.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Duplicated')));
        Navigator.of(context).pop(true);
      }
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${_plan?['name'] ?? 'this plan'}"?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repo.delete(widget.id);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _openAssign() async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AssignMembersSheet(planId: widget.id, initiallyAssigned: _assigned),
    );
    if (changed == true) _load();
  }

  void _sendToMember(Map<String, dynamic> member) {
    final name = (member['name'] ?? '').toString();
    final phone = (member['phone'] ?? '').toString();
    final content = _contentCtrl.text.replaceAll('{{name}}', name.split(' ').first);
    if (content.isEmpty || phone.isEmpty) return;
    launchUrl(Uri.parse(waLink(phone, content)), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: Text(_plan?['name']?.toString() ?? 'Plan'),
        actions: [
          IconButton(icon: const Icon(Icons.copy_outlined), tooltip: 'Duplicate', onPressed: _loading ? null : _duplicate),
          IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Delete', onPressed: _loading ? null : _delete),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: TextStyle(color: c.danger)))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Plan name')),
                    const SizedBox(height: 12),
                    TextField(controller: _contentCtrl, maxLines: 16, decoration: const InputDecoration(labelText: 'Content', alignLabelWithHint: true)),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(onPressed: _openAssign, icon: const Icon(Icons.people_outline), label: Text('Assigned to ${_assigned.length} member${_assigned.length == 1 ? '' : 's'}')),
                    if (_assigned.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      ..._assigned.map((a) {
                        final member = (a as Map).cast<String, dynamic>();
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(border: Border.all(color: c.line), borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
                          child: Row(children: [
                            Expanded(
                              child: Text.rich(
                                TextSpan(children: [
                                  TextSpan(text: member['name']?.toString() ?? '', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                  TextSpan(text: '  ·  ${member['code'] ?? ''}', style: TextStyle(color: c.muted, fontSize: 12)),
                                ]),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => _sendToMember(member),
                              icon: Icon(Icons.chat_outlined, size: 14, color: c.ok),
                              label: Text('Send', style: TextStyle(color: c.ok, fontSize: 13)),
                            ),
                          ]),
                        );
                      }),
                    ],
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _saving ? null : _save,
                      child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save'),
                    ),
                  ],
                ),
    );
  }
}
