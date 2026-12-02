import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import 'membership_actions_repository.dart';

const paymentMethodsShort = ['cash', 'upi', 'card', 'bank'];

/// Freeze / unfreeze / cancel a membership (memberships.ts, mounted at /memberships).
/// Returns true if something changed. A stateless dialog sequence (no setState
/// of its own, bar one dropdown's local StatefulBuilder) — not a screen, so no
/// Cubit; the network calls go through MembershipActionsRepository for consistency.
Future<bool> showMembershipActionDialog(BuildContext context, {required String membershipId, required String status, MembershipActionsRepository repository = const MembershipActionsRepository()}) async {
  final action = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Membership'),
      children: [
        if (status != 'frozen') SimpleDialogOption(onPressed: () => Navigator.pop(context, 'freeze'), child: const Text('Freeze')),
        if (status == 'frozen') SimpleDialogOption(onPressed: () => Navigator.pop(context, 'unfreeze'), child: const Text('End freeze now')),
        SimpleDialogOption(onPressed: () => Navigator.pop(context, 'cancel'), child: const Text('Cancel plan')),
      ],
    ),
  );
  if (action == null) return false;

  if (action == 'unfreeze') {
    try {
      await repository.unfreeze(membershipId);
      return true;
    } on ApiError catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      return false;
    }
  }

  if (action == 'freeze') {
    final fromCtrl = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 10));
    final toCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Freeze membership'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: fromCtrl, decoration: const InputDecoration(labelText: 'From (YYYY-MM-DD)')),
            const SizedBox(height: 12),
            TextField(controller: toCtrl, decoration: const InputDecoration(labelText: 'To (YYYY-MM-DD)')),
            const SizedBox(height: 12),
            TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Freeze')),
        ],
      ),
    );
    if (confirmed != true) return false;
    try {
      await repository.freeze(membershipId, from: fromCtrl.text.trim(), to: toCtrl.text.trim(), reason: reasonCtrl.text.trim());
      return true;
    } on ApiError catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      return false;
    }
  }

  // cancel
  final reasonCtrl = TextEditingController();
  final refundCtrl = TextEditingController();
  String method = 'cash';
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Cancel plan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason')),
            const SizedBox(height: 12),
            TextField(controller: refundCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Refund amount (₹, optional)')),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: method,
              decoration: const InputDecoration(labelText: 'Refund method'),
              items: paymentMethodsShort.map((m) => DropdownMenuItem(value: m, child: Text(m.toUpperCase()))).toList(),
              onChanged: (v) => setDialogState(() => method = v ?? method),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Back')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Cancel plan')),
        ],
      ),
    ),
  );
  if (confirmed != true || reasonCtrl.text.trim().length < 3) return false;
  try {
    final refundAmount = double.tryParse(refundCtrl.text) ?? 0;
    final refund = refundAmount > 0 ? {'amount': (refundAmount * 100).round(), 'method': method} : null;
    await repository.cancel(membershipId, reason: reasonCtrl.text.trim(), refund: refund);
    return true;
  } on ApiError catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    return false;
  }
}
