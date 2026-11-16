import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import '../staff_session.dart';

const staffRoles = ['owner', 'manager', 'receptionist', 'trainer'];

/// Staff account list + add/edit — admin.ts /staff (staff.manage perm).
class StaffTab extends StatefulWidget {
  const StaffTab({super.key});
  @override
  State<StaffTab> createState() => _StaffTabState();
}

class _StaffTabState extends State<StaffTab> {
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
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/staff');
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
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        heroTag: 'staff-fab',
        onPressed: () async {
          final changed = await showDialog<bool>(context: context, builder: (context) => const _StaffFormDialog());
          if (changed == true) _load();
        },
        child: const Icon(Icons.person_add_outlined),
      ),
      body: Column(
        children: [
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: _items.isEmpty
                    ? const [EmptyRow('No staff yet.')]
                    : _items.map((s) {
                        final m = (s as Map).cast<String, dynamic>();
                        final active = m['active'] != false;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(m['name']?.toString() ?? '', style: TextStyle(color: active ? null : c.muted)),
                            subtitle: Text('${m['role']} · ${m['email'] ?? ''}'),
                            trailing: active ? null : const Text('Inactive'),
                            onTap: () async {
                              final changed = await showDialog<bool>(context: context, builder: (context) => _StaffFormDialog(staff: m));
                              if (changed == true) _load();
                            },
                          ),
                        );
                      }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StaffFormDialog extends StatefulWidget {
  final Map<String, dynamic>? staff;
  const _StaffFormDialog({this.staff});
  @override
  State<_StaffFormDialog> createState() => _StaffFormDialogState();
}

class _StaffFormDialogState extends State<_StaffFormDialog> {
  late final _nameCtrl = TextEditingController(text: widget.staff?['name']?.toString() ?? '');
  late final _emailCtrl = TextEditingController(text: widget.staff?['email']?.toString() ?? '');
  late final _phoneCtrl = TextEditingController(text: widget.staff?['phone']?.toString() ?? '');
  final _passwordCtrl = TextEditingController();
  late String _role = widget.staff?['role']?.toString() ?? 'receptionist';
  late bool _active = widget.staff?['active'] != false;
  String? _error;
  bool _saving = false;

  bool get _isEdit => widget.staff != null;
  bool get _isSelf => _isEdit && widget.staff!['_id'] == StaffSession.instance.user?.userId;

  Future<void> _save() async {
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      if (_isEdit) {
        final body = <String, dynamic>{'name': _nameCtrl.text.trim(), 'email': _emailCtrl.text.trim(), 'phone': _phoneCtrl.text.trim(), 'role': _role, 'active': _active};
        if (_passwordCtrl.text.isNotEmpty) body['password'] = _passwordCtrl.text;
        await StaffApiClient.instance.patch('/staff/${widget.staff!['_id']}', body);
      } else {
        await StaffApiClient.instance.post('/staff', {
          'name': _nameCtrl.text.trim(),
          'email': _emailCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim(),
          'role': _role,
          'password': _passwordCtrl.text,
        });
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Dialog(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RepwiseRadius.lg)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_isEdit ? 'Edit staff' : 'Add staff', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 20),
                TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
                const SizedBox(height: 12),
                TextField(controller: _emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
                const SizedBox(height: 12),
                TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: staffRoles.where((r) => r != 'owner' || widget.staff?['role'] == 'owner').map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                  onChanged: (v) => setState(() => _role = v ?? _role),
                ),
                const SizedBox(height: 12),
                TextField(controller: _passwordCtrl, obscureText: true, decoration: InputDecoration(labelText: _isEdit ? 'Reset password (optional)' : 'Temporary password')),
                if (_isEdit && !_isSelf) ...[
                  const SizedBox(height: 4),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Active'), value: _active, onChanged: (v) => setState(() => _active = v)),
                ],
                if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: c.danger, fontSize: 13))),
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(side: BorderSide(color: c.lineStrong)),
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _saving ? null : _save,
                      child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save'),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
