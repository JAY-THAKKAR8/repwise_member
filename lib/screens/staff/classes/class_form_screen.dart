import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import '../plans/plans_screen.dart' show planColorSwatches;
import 'class_form_cubit.dart';
import 'classes_repository.dart';
import 'classes_screen.dart' show classDayShort;

const _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const _classColors = ['red', 'blue', 'yellow', 'green', 'black', 'white'];

/// Create/edit one class occurrence, plus (when editing) its roster —
/// mirrors web's combined ClassSheet+Roster on the /classes page. `classItem`
/// null means "new"; creating lets you pick several days at once (one
/// occurrence per day, each with its own trainer/roster afterwards), editing
/// only ever moves this one occurrence to a different single day.
class ClassFormScreen extends StatelessWidget {
  final Map<String, dynamic>? classItem;
  final List<dynamic> allClasses;
  final ClassesRepository repository;
  const ClassFormScreen({super.key, this.classItem, this.allClasses = const [], this.repository = const ClassesRepository()});

  @override
  Widget build(BuildContext context) {
    final isNew = classItem == null;
    return BlocProvider(
      create: (_) {
        final cubit = ClassFormCubit(repository, classId: classItem?['_id']?.toString());
        cubit.loadTrainers();
        if (!isNew) cubit.loadRoster();
        return cubit;
      },
      child: _ClassFormView(classItem: classItem, allClasses: allClasses),
    );
  }
}

class _ClassFormView extends StatefulWidget {
  final Map<String, dynamic>? classItem;
  final List<dynamic> allClasses;
  const _ClassFormView({required this.classItem, required this.allClasses});

  @override
  State<_ClassFormView> createState() => _ClassFormViewState();
}

class _ClassFormViewState extends State<_ClassFormView> {
  final _nameCtrl = TextEditingController();
  final _startCtrl = TextEditingController(text: '10:00');
  final _endCtrl = TextEditingController(text: '11:00');
  final _capacityCtrl = TextEditingController(text: '0');
  final _priceCtrl = TextEditingController();
  String _trainerId = '';
  late Set<int> _days;
  String _color = 'blue';

  bool get _isNew => widget.classItem == null;

  @override
  void initState() {
    super.initState();
    final item = widget.classItem;
    if (item != null) {
      _nameCtrl.text = item['name']?.toString() ?? '';
      _trainerId = item['trainerId']?.toString() ?? '';
      _days = {((item['day'] ?? 0) as num).toInt()};
      _startCtrl.text = item['start']?.toString() ?? '10:00';
      _endCtrl.text = item['end']?.toString() ?? '11:00';
      _capacityCtrl.text = ((item['capacity'] ?? 0) as num).toInt().toString();
      final price = ((item['price'] ?? 0) as num).toInt();
      _priceCtrl.text = price > 0 ? (price / 100).toString() : '';
      _color = item['color']?.toString() ?? 'blue';
    } else {
      _days = {0};
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    _capacityCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  void _toggleDay(int d) {
    setState(() {
      if (_isNew) {
        if (_days.contains(d)) {
          if (_days.length > 1) _days.remove(d);
        } else {
          _days.add(d);
        }
      } else {
        _days = {d};
      }
    });
  }

  Future<void> _pickTime(TextEditingController ctrl) async {
    final parts = ctrl.text.split(':');
    final initial = TimeOfDay(hour: int.tryParse(parts.elementAtOrNull(0) ?? '') ?? 10, minute: int.tryParse(parts.elementAtOrNull(1) ?? '') ?? 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (ctx, child) => MediaQuery(data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (picked != null) setState(() => ctrl.text = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}');
  }

  void _save(BuildContext context) {
    final cubit = context.read<ClassFormCubit>();
    final body = {
      'name': _nameCtrl.text.trim(),
      if (_trainerId.isNotEmpty) 'trainerId': _trainerId,
      'start': _startCtrl.text,
      'end': _endCtrl.text,
      'capacity': int.tryParse(_capacityCtrl.text) ?? 0,
      'price': ((double.tryParse(_priceCtrl.text) ?? 0) * 100).round(),
      'color': _color,
      if (!_isNew) 'day': _days.first,
    };
    cubit.save(body, days: _isNew ? _days.toList() : null);
  }

  Future<void> _delete(BuildContext context) async {
    await context.read<ClassFormCubit>().delete();
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove "${widget.classItem?['name'] ?? 'this class'}"?'),
        content: const Text('Members enrolled in it stay as members — this only removes the class slot and its roster.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirmed == true && mounted) _delete(context);
  }

  Future<Map<String, dynamic>?> _pickMember(BuildContext context, ClassFormCubit cubit) async {
    final searchCtrl = TextEditingController();
    List<dynamic> results = [];
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheetState) {
        return AlertDialog(
          title: const Text('Add member'),
          content: SizedBox(
            width: 320,
            height: 320,
            child: Column(children: [
              TextField(
                controller: searchCtrl,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'Name, phone or code', prefixIcon: Icon(Icons.search)),
                onChanged: (v) async {
                  if (v.trim().length < 2) return setSheetState(() => results = []);
                  final r = await cubit.searchMembers(v);
                  setSheetState(() => results = r);
                },
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView(
                  children: results.map((m) {
                    final mm = (m as Map).cast<String, dynamic>();
                    return ListTile(
                      title: Text(mm['name']?.toString() ?? ''),
                      subtitle: Text('${mm['code'] ?? ''} · ${mm['phone'] ?? ''}'),
                      onTap: () => Navigator.pop(ctx, mm),
                    );
                  }).toList(),
                ),
              ),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel'))],
        );
      }),
    );
  }

  Future<void> _enroll(BuildContext context) async {
    final cubit = context.read<ClassFormCubit>();
    final member = await _pickMember(context, cubit);
    if (member == null) return;
    final r = await cubit.enroll(member['_id'].toString());
    if (!mounted || r == null) return;
    final invoiceTotal = (r['invoiceTotal'] as num?)?.toInt();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(invoiceTotal != null ? 'Enrolled ${member['name']} — invoice ${inr(invoiceTotal / 100)} created, collect it from their profile.' : 'Enrolled ${member['name']}'),
    ));
  }

  Future<void> _charge(BuildContext context, Map<String, dynamic> row) async {
    final cubit = context.read<ClassFormCubit>();
    final r = await cubit.charge(row['memberId'].toString());
    if (!mounted || r == null) return;
    final invoiceTotal = (r['invoiceTotal'] as num?)?.toInt();
    if (invoiceTotal != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Charged ${row['memberName']} ${inr(invoiceTotal / 100)} — collect it from their profile.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isNew = _isNew;
    final item = widget.classItem;
    final siblings = !isNew && item != null
        ? widget.allClasses.where((cl) => (cl as Map)['_id'] != item['_id'] && (cl['name']?.toString() ?? '').trim().toLowerCase() == (item['name']?.toString() ?? '').trim().toLowerCase()).toList()
        : const [];
    siblings.sort((a, b) => (((a as Map)['day'] ?? 0) as num).compareTo(((b as Map)['day'] ?? 0) as num));

    return BlocConsumer<ClassFormCubit, ClassFormState>(
      listenWhen: (prev, next) => (prev.snackbarError != next.snackbarError && next.snackbarError != null) || (!prev.done && next.done) || (!prev.deleted && next.deleted),
      listener: (context, state) {
        if (state.snackbarError != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
          context.read<ClassFormCubit>().clearSnackbarError();
        }
        if (state.done || state.deleted) Navigator.of(context).pop(true);
      },
      builder: (context, state) {
        final cubit = context.read<ClassFormCubit>();
        final trainers = state.trainers;
        return Scaffold(
          appBar: AppBar(
            title: Text(isNew ? 'New class' : (item?['name']?.toString() ?? 'Class')),
            actions: [
              if (!isNew)
                IconButton(
                  icon: state.deleting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.delete_outline),
                  tooltip: 'Remove',
                  onPressed: state.deleting ? null : () => _confirmDelete(context),
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Class name', hintText: 'e.g. Morning Zumba')),
              const SizedBox(height: 16),
              Text(isNew ? 'Days' : 'Day', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              Text(
                isNew
                    ? 'Pick every day to run this class on — each becomes its own occurrence with its own trainer and roster.'
                    : 'Which day this specific occurrence runs — its trainer and roster are only for this day.',
                style: TextStyle(color: c.muted, fontSize: 12),
              ),
              const SizedBox(height: 8),
              Row(
                children: List.generate(7, (d) {
                  final selected = _days.contains(d);
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onTap: () => _toggleDay(d),
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: selected ? RepwiseColors.plum : c.surface2,
                        child: Text(_dayLetters[d], style: TextStyle(color: selected ? Colors.white : c.ink2, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  );
                }),
              ),
              if (siblings.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('"${item?['name'] ?? ''}" also runs on', style: TextStyle(color: c.ink2, fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: siblings.map((s) {
                          final sm = (s as Map).cast<String, dynamic>();
                          return ActionChip(
                            label: Text('${classDayShort[(sm['day'] as num).toInt()]} · ${sm['start']}'),
                            onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ClassFormScreen(classItem: sm, allClasses: widget.allClasses))),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              state.loadingTrainers
                  ? const LinearProgressIndicator(minHeight: 2)
                  : DropdownButtonFormField<String>(
                      initialValue: _trainerId,
                      decoration: const InputDecoration(labelText: 'Trainer'),
                      items: [
                        const DropdownMenuItem(value: '', child: Text('Unassigned')),
                        ...trainers.map((t) => DropdownMenuItem(value: (t as Map)['_id'].toString(), child: Text(t['name']?.toString() ?? ''))),
                      ],
                      onChanged: (v) => setState(() => _trainerId = v ?? ''),
                    ),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _startCtrl,
                    readOnly: true,
                    onTap: () => _pickTime(_startCtrl),
                    decoration: const InputDecoration(labelText: 'Start', suffixIcon: Icon(Icons.access_time, size: 18)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _endCtrl,
                    readOnly: true,
                    onTap: () => _pickTime(_endCtrl),
                    decoration: const InputDecoration(labelText: 'End', suffixIcon: Icon(Icons.access_time, size: 18)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: _capacityCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Capacity', hintText: '0 = no limit'))),
              ]),
              const SizedBox(height: 16),
              TextField(
                controller: _priceCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Class fee',
                  prefixText: '₹',
                  hintText: '0',
                  helperText: "Charged once, as an invoice, when a member enrolls — leave blank if it's free.",
                  helperMaxLines: 2,
                ),
              ),
              const SizedBox(height: 16),
              const Text('Colour', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 8),
              Row(
                children: _classColors.map((col) {
                  final selected = _color == col;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => setState(() => _color = col),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: planColorSwatches[col],
                          shape: BoxShape.circle,
                          border: col == 'white' ? Border.all(color: c.lineStrong) : null,
                          boxShadow: selected ? [BoxShadow(color: c.accent, blurRadius: 0, spreadRadius: 2)] : null,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (state.error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(state.error!, style: TextStyle(color: c.danger))),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: state.saving ? null : () => _save(context),
                child: state.saving
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(isNew ? 'Create class' : 'Save changes'),
              ),
              if (!isNew) ...[
                const Divider(height: 32),
                _roster(context, c, cubit, state, item!),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _roster(BuildContext context, RepwiseColorSet c, ClassFormCubit cubit, ClassFormState state, Map<String, dynamic> item) {
    final price = state.rosterPrice;
    final roster = state.roster;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          const Expanded(child: Text('Roster', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
          if (price > 0 && roster != null) Text('Billing for ${_monthLabel()}', style: TextStyle(color: c.muted, fontSize: 11)),
        ]),
        const SizedBox(height: 8),
        if (state.rosterLoading && roster == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        else if (roster == null || roster.isEmpty)
          const EmptyRow('No members enrolled yet.')
        else
          ...roster.map((r) {
            final row = (r as Map).cast<String, dynamic>();
            final billedThisMonth = row['billedThisMonth'] == true;
            final lastInvoice = (row['lastInvoice'] as Map?)?.cast<String, dynamic>();
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(children: [
                InitialsAvatar(name: row['memberName']?.toString() ?? '', size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(row['memberName']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      if (price > 0)
                        Text(
                          billedThisMonth
                              ? 'Billed this month${lastInvoice?['status'] == 'paid' ? ' · paid' : lastInvoice != null ? ' · pending' : ''}'
                              : lastInvoice != null
                                  ? 'Last billed ${formatDate(lastInvoice['date'] as String?)} — not this month'
                                  : 'Never billed',
                          style: TextStyle(color: billedThisMonth ? c.ok : c.warn, fontSize: 11),
                        ),
                    ],
                  ),
                ),
                if (price > 0)
                  TextButton(
                    style: TextButton.styleFrom(backgroundColor: billedThisMonth ? c.surface2 : c.warnSoft, foregroundColor: billedThisMonth ? c.muted : c.warn, minimumSize: const Size(0, 32)),
                    onPressed: () => _charge(context, row),
                    child: Text('Charge ${inr(price / 100)}', style: const TextStyle(fontSize: 12)),
                  ),
                IconButton(icon: Icon(Icons.close, size: 18, color: c.muted), onPressed: () => cubit.unenroll(row['memberId'].toString())),
              ]),
            );
          }),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: () => _enroll(context), icon: const Icon(Icons.person_add_alt_outlined, size: 16), label: const Text('Add member by name, phone or code')),
      ],
    );
  }

  String _monthLabel() {
    const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    return months[DateTime.now().month - 1];
  }
}
