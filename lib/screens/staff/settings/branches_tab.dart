import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import '../staff_session.dart';
import 'branches_cubit.dart';
import 'branches_repository.dart';

/// Branch list + add/edit. A trial-plan gym is capped at 1 active branch and an
/// extra branch may require payment (/branches returns `paymentRequired` in
/// that case) — handled here by opening the payment link externally rather than
/// building a native Razorpay checkout. List Bloc/Cubit-converted; the form
/// dialog stays setState (one-shot form, opens/saves/closes).
class BranchesTab extends StatelessWidget {
  const BranchesTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => BranchesCubit(const BranchesRepository())..load(),
      child: const _BranchesView(),
    );
  }
}

class _BranchesView extends StatelessWidget {
  const _BranchesView();

  Future<void> _openForm(BuildContext context, BranchesCubit cubit, [Map<String, dynamic>? branch]) async {
    final canWrite = StaffSession.instance.can('settings.write');
    if (!canWrite) return;
    final changed = await showDialog<bool>(context: context, builder: (context) => _BranchFormDialog(branch: branch));
    if (changed == true) cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<BranchesCubit, BranchesState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<BranchesCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<BranchesCubit>();
        if (state.loading && state.firstLoad) return const Center(child: CircularProgressIndicator());
        if (state.error != null && state.firstLoad) return Center(child: Text(state.error!, style: TextStyle(color: c.danger)));
        return Scaffold(
          floatingActionButton: StaffSession.instance.can('settings.write') ? FloatingActionButton(heroTag: 'branches-fab', onPressed: () => _openForm(context, cubit), child: const Icon(Icons.add)) : null,
          body: Column(
            children: [
              if (state.loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: cubit.load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: state.items.isEmpty
                        ? const [EmptyRow('No branches yet.')]
                        : state.items.map((b) {
                            final m = (b as Map).cast<String, dynamic>();
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                title: Text(m['name']?.toString() ?? ''),
                                subtitle: Text('${m['city'] ?? ''} · ${m['invoicePrefix'] ?? ''}${m['active'] == false ? ' · inactive' : ''}'),
                                onTap: () => _openForm(context, cubit, m),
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

class _BranchFormDialog extends StatefulWidget {
  final Map<String, dynamic>? branch;
  const _BranchFormDialog({this.branch});
  @override
  State<_BranchFormDialog> createState() => _BranchFormDialogState();
}

class _BranchFormDialogState extends State<_BranchFormDialog> {
  late final _nameCtrl = TextEditingController(text: widget.branch?['name']?.toString() ?? '');
  late final _cityCtrl = TextEditingController(text: widget.branch?['city']?.toString() ?? '');
  late final _addressCtrl = TextEditingController(text: widget.branch?['address']?.toString() ?? '');
  late final _phoneCtrl = TextEditingController(text: widget.branch?['phone']?.toString() ?? '');
  late final _prefixCtrl = TextEditingController(text: widget.branch?['invoicePrefix']?.toString() ?? '');
  late bool _active = widget.branch?['active'] != false;
  String? _error;
  bool _saving = false;

  Future<void> _save() async {
    setState(() {
      _error = null;
      _saving = true;
    });
    final body = {
      'name': _nameCtrl.text.trim(),
      'city': _cityCtrl.text.trim(),
      'address': _addressCtrl.text.trim(),
      'phone': _phoneCtrl.text.trim(),
      'invoicePrefix': _prefixCtrl.text.trim().toUpperCase(),
      'active': _active,
    };
    try {
      final Map<String, dynamic> r;
      if (widget.branch != null) {
        r = await StaffApiClient.instance.patch('/branches/${widget.branch!['_id']}', body);
      } else {
        r = await StaffApiClient.instance.post('/branches', body);
      }
      if (r['paymentRequired'] == true) {
        setState(() => _error = 'Adding this branch needs payment — finish that from the web portal, then it will appear here.');
        return;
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
      // Without these, Material 3 tints the dialog surface toward the input
      // fields' own fill color, so the border/label contrast washes out.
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
                Text(widget.branch != null ? 'Edit branch' : 'New branch', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 20),
                TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
                const SizedBox(height: 12),
                TextField(controller: _cityCtrl, decoration: const InputDecoration(labelText: 'City')),
                const SizedBox(height: 12),
                TextField(controller: _addressCtrl, decoration: const InputDecoration(labelText: 'Address')),
                const SizedBox(height: 12),
                TextField(controller: _phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
                const SizedBox(height: 12),
                TextField(controller: _prefixCtrl, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Invoice prefix')),
                const SizedBox(height: 4),
                SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Active'), value: _active, onChanged: (v) => setState(() => _active = v)),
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
