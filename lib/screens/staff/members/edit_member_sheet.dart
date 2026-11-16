import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';

/// Edit profile fields + WhatsApp opt-in (PATCH /members/:id).
class EditMemberSheet extends StatefulWidget {
  final Map<String, dynamic> member;
  const EditMemberSheet({super.key, required this.member});
  @override
  State<EditMemberSheet> createState() => _EditMemberSheetState();
}

class _EditMemberSheetState extends State<EditMemberSheet> {
  late final _nameCtrl = TextEditingController(text: widget.member['name']?.toString() ?? '');
  late final _phoneCtrl = TextEditingController(text: widget.member['phone']?.toString() ?? '');
  late final _emailCtrl = TextEditingController(text: widget.member['email']?.toString() ?? '');
  late final _addressCtrl = TextEditingController(text: widget.member['address']?.toString() ?? '');
  late bool _whatsapp = (widget.member['consent'] as Map?)?['whatsapp'] == true;
  String? _error;
  bool _saving = false;

  Future<void> _save() async {
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      await StaffApiClient.instance.patch('/members/${widget.member['_id']}', {
        'name': _nameCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'email': _emailCtrl.text.trim(),
        'address': _addressCtrl.text.trim(),
        'whatsappOptIn': _whatsapp,
      });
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
    return Scaffold(
      appBar: AppBar(title: const Text('Edit member')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 12),
            TextField(controller: _phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
            const SizedBox(height: 12),
            TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
            const SizedBox(height: 12),
            TextField(controller: _addressCtrl, decoration: const InputDecoration(labelText: 'Address')),
            const SizedBox(height: 12),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('WhatsApp opt-in'), value: _whatsapp, onChanged: (v) => setState(() => _whatsapp = v)),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: c.danger))),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
