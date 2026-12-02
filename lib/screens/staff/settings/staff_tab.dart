import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import '../staff_session.dart';
import 'staff_list_cubit.dart';
import 'staff_repository.dart';

const staffRoles = ['owner', 'manager', 'receptionist', 'trainer'];
const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

class ShiftSlot {
  final int day;
  final String start;
  final String end;
  final String label;
  const ShiftSlot({required this.day, required this.start, required this.end, this.label = ''});

  factory ShiftSlot.fromJson(Map<String, dynamic> j) => ShiftSlot(day: (j['day'] as num?)?.toInt() ?? 0, start: j['start']?.toString() ?? '', end: j['end']?.toString() ?? '', label: j['label']?.toString() ?? '');

  Map<String, dynamic> toJson() => {'day': day, 'start': start, 'end': end, 'label': label};
}

/// Staff account list + add/edit — admin.ts /staff (staff.manage perm). List
/// Bloc/Cubit-converted; the form dialog stays setState (one-shot form).
class StaffTab extends StatelessWidget {
  const StaffTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => StaffListCubit(const StaffRepository())..load(),
      child: const _StaffListView(),
    );
  }
}

class _StaffListView extends StatelessWidget {
  const _StaffListView();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<StaffListCubit, StaffListState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<StaffListCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<StaffListCubit>();
        if (state.loading && state.firstLoad) return const Center(child: CircularProgressIndicator());
        if (state.error != null && state.firstLoad) return Center(child: Text(state.error!, style: TextStyle(color: c.danger)));
        return Scaffold(
          floatingActionButton: FloatingActionButton(
            heroTag: 'staff-fab',
            onPressed: () async {
              final changed = await showDialog<bool>(context: context, builder: (context) => const _StaffFormDialog());
              if (changed == true) cubit.load();
            },
            child: const Icon(Icons.person_add_outlined),
          ),
          body: Column(
            children: [
              if (StaffSession.instance.can('staff.manage'))
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => showDialog<void>(context: context, builder: (_) => const _PermsMatrixDialog()),
                      icon: const Icon(Icons.shield_outlined, size: 16),
                      label: const Text('Permission matrix'),
                    ),
                  ),
                ),
              if (state.loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: cubit.load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: state.items.isEmpty
                        ? const [EmptyRow('No staff yet.')]
                        : state.items.map((s) {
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
                                  if (changed == true) cubit.load();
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
      },
    );
  }
}

const _roleColLabel = {'manager': 'Manager', 'receptionist': 'Front desk', 'trainer': 'Trainer'};

/// Read-only: every PERMS key grouped by feature, one column per role.
/// Mirrors web's PermsMatrixDialog — transparency only, roles aren't editable
/// per-gym.
class _PermsMatrixDialog extends StatefulWidget {
  const _PermsMatrixDialog();
  @override
  State<_PermsMatrixDialog> createState() => _PermsMatrixDialogState();
}

class _PermsMatrixDialogState extends State<_PermsMatrixDialog> {
  final _repo = const StaffRepository();
  Map<String, dynamic>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await _repo.fetchPermsMatrix();
      if (mounted) setState(() => _data = r);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = (_data?['items'] as List?)?.cast<dynamic>() ?? [];
    final roles = (_data?['roles'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final groups = items.map((e) => (e as Map)['group'].toString()).toSet().toList();
    return Dialog(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RepwiseRadius.lg)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 600),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Staff permission matrix', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Every feature flag staff roles can have, grouped by area. Owner always has full access.', style: TextStyle(color: c.muted, fontSize: 12.5)),
              const SizedBox(height: 12),
              Expanded(
                child: _error != null
                    ? Text(_error!, style: TextStyle(color: c.danger))
                    : _data == null
                        ? const Center(child: CircularProgressIndicator())
                        : SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: groups.map((g) {
                                final groupItems = items.where((e) => (e as Map)['group'] == g).toList();
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 14),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(g.toUpperCase(), style: TextStyle(color: c.ink2, fontWeight: FontWeight.w700, fontSize: 11.5, letterSpacing: 0.4)),
                                      const SizedBox(height: 4),
                                      Table(
                                        columnWidths: {0: const FlexColumnWidth(2), for (var i = 0; i < roles.length; i++) i + 1: const FlexColumnWidth(1)},
                                        children: [
                                          TableRow(children: [
                                            const Padding(padding: EdgeInsets.symmetric(vertical: 4), child: Text('Permission', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
                                            ...roles.map((r) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(_roleColLabel[r] ?? r, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)))),
                                          ]),
                                          ...groupItems.map((e) {
                                            final m = (e as Map).cast<String, dynamic>();
                                            final itemRoles = ((m['roles'] as List?) ?? []).map((r) => r.toString()).toSet();
                                            return TableRow(children: [
                                              Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(m['label']?.toString() ?? '', style: TextStyle(color: c.ink2, fontSize: 12.5))),
                                              ...roles.map((r) => Padding(
                                                    padding: const EdgeInsets.symmetric(vertical: 4),
                                                    child: Icon(itemRoles.contains(r) ? Icons.check : Icons.close, size: 14, color: itemRoles.contains(r) ? c.ok : c.muted.withValues(alpha: 0.4)),
                                                  )),
                                            ]);
                                          }),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
              ),
              Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))),
            ],
          ),
        ),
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
  late final _commissionCtrl = TextEditingController(text: widget.staff?['commissionPerSession'] != null ? (((widget.staff!['commissionPerSession'] as num)) / 100).toString() : '');
  late String _role = widget.staff?['role']?.toString() ?? 'receptionist';
  late bool _active = widget.staff?['active'] != false;
  late List<ShiftSlot> _shiftSlots = ((widget.staff?['shiftSlots'] as List?) ?? []).map((e) => ShiftSlot.fromJson((e as Map).cast<String, dynamic>())).toList();
  String? _error;
  bool _saving = false;

  bool get _isEdit => widget.staff != null;
  bool get _isSelf => _isEdit && widget.staff!['_id'] == StaffSession.instance.user?.userId;

  Future<void> _save() async {
    setState(() {
      _error = null;
      _saving = true;
    });
    final commissionPaise = ((double.tryParse(_commissionCtrl.text) ?? 0) * 100).round();
    try {
      if (_isEdit) {
        final body = <String, dynamic>{
          'name': _nameCtrl.text.trim(),
          'email': _emailCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim(),
          'role': _role,
          'active': _active,
          'commissionPerSession': commissionPaise,
          'shiftSlots': _shiftSlots.map((s) => s.toJson()).toList(),
        };
        if (_passwordCtrl.text.isNotEmpty) body['password'] = _passwordCtrl.text;
        await StaffApiClient.instance.patch('/staff/${widget.staff!['_id']}', body);
      } else {
        await StaffApiClient.instance.post('/staff', {
          'name': _nameCtrl.text.trim(),
          'email': _emailCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim(),
          'commissionPerSession': commissionPaise,
          'shiftSlots': _shiftSlots.map((s) => s.toJson()).toList(),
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
                TextField(controller: _commissionCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Commission per PT session', prefixText: '₹')),
                const SizedBox(height: 16),
                Text('Shift roster', style: TextStyle(color: c.ink2, fontWeight: FontWeight.w700, fontSize: 12.5)),
                const SizedBox(height: 4),
                _ShiftRosterEditor(slots: _shiftSlots, onChanged: (v) => setState(() => _shiftSlots = v)),
                const SizedBox(height: 16),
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

/// Per-day duty-slot list — add/remove only, no drag/reorder. Purely
/// informational (doesn't affect attendance or payroll). Mirrors web's
/// ShiftRoster.
class _ShiftRosterEditor extends StatefulWidget {
  final List<ShiftSlot> slots;
  final ValueChanged<List<ShiftSlot>> onChanged;
  const _ShiftRosterEditor({required this.slots, required this.onChanged});

  @override
  State<_ShiftRosterEditor> createState() => _ShiftRosterEditorState();
}

class _ShiftRosterEditorState extends State<_ShiftRosterEditor> {
  int _day = 0;
  TimeOfDay _start = const TimeOfDay(hour: 10, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 14, minute: 0);
  final _labelCtrl = TextEditingController();

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  String _fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  void _add() {
    final start = _fmt(_start);
    final end = _fmt(_end);
    if (end.compareTo(start) <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('End time must be after start time.')));
      return;
    }
    widget.onChanged([...widget.slots, ShiftSlot(day: _day, start: start, end: end, label: _labelCtrl.text.trim())]);
    _labelCtrl.clear();
  }

  void _remove(int index) {
    final next = [...widget.slots];
    next.removeAt(index);
    widget.onChanged(next);
  }

  Future<void> _pickTime(bool isStart) async {
    final picked = await showTimePicker(context: context, initialTime: isStart ? _start : _end);
    if (picked == null) return;
    setState(() => isStart ? _start = picked : _end = picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...List.generate(_weekdays.length, (d) {
          final daySlots = widget.slots.asMap().entries.where((e) => e.value.day == d).toList();
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(border: Border.all(color: c.lineStrong), borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_weekdays[d], style: TextStyle(color: c.ink2, fontWeight: FontWeight.w700, fontSize: 12)),
                if (daySlots.isEmpty)
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text('No shift set', style: TextStyle(color: c.muted, fontSize: 12)))
                else
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: daySlots.map((e) {
                        final s = e.value;
                        return Chip(
                          label: Text('${s.label.isNotEmpty ? '${s.label}: ' : ''}${s.start}–${s.end}', style: const TextStyle(fontSize: 12)),
                          onDeleted: () => _remove(e.key),
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          );
        }),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DropdownButton<int>(
                value: _day,
                items: List.generate(_weekdays.length, (d) => DropdownMenuItem(value: d, child: Text(_weekdays[d]))),
                onChanged: (v) => setState(() => _day = v ?? _day),
              ),
              OutlinedButton(onPressed: () => _pickTime(true), child: Text('Start ${_fmt(_start)}')),
              OutlinedButton(onPressed: () => _pickTime(false), child: Text('End ${_fmt(_end)}')),
              SizedBox(width: 140, child: TextField(controller: _labelCtrl, decoration: const InputDecoration(hintText: 'Label (e.g. Morning)', isDense: true))),
              ElevatedButton(onPressed: _add, child: const Text('Add slot')),
            ],
          ),
        ),
      ],
    );
  }
}
