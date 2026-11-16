import 'package:flutter/material.dart';
import '../../../auth_store.dart';
import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../login_screen.dart';
import '../staff_session.dart';
import '../totp_setup_screen.dart';

/// Change password, 2FA on/off, sign out everywhere — self-service, no gym
/// permission gate (auth.ts /change-password, /2fa/disable, /logout-all).
class SecurityTab extends StatefulWidget {
  const SecurityTab({super.key});
  @override
  State<SecurityTab> createState() => _SecurityTabState();
}

class _SecurityTabState extends State<SecurityTab> {
  final _currentCtrl = TextEditingController();
  final _nextCtrl = TextEditingController();
  String? _error;
  bool _saving = false;

  Future<void> _changePassword() async {
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/auth/change-password', {'current': _currentCtrl.text, 'next': _nextCtrl.text});
      final token = r['token'] as String?;
      if (token != null) await AuthStore.instance.saveStaffToken(token);
      _currentCtrl.clear();
      _nextCtrl.clear();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password changed')));
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _disable2fa() async {
    final passwordCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Turn off two-step sign-in'),
        content: TextField(controller: passwordCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Turn off')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await StaffApiClient.instance.post('/auth/2fa/disable', {'password': passwordCtrl.text});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Two-step sign-in turned off')));
      setState(() {});
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _signOutEverywhere() async {
    try {
      await StaffApiClient.instance.post('/auth/logout-all');
    } on ApiError catch (_) {}
    await AuthStore.instance.clearStaffToken();
    StaffSession.instance.clear();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Change password', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(controller: _currentCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Current password')),
          const SizedBox(height: 12),
          TextField(controller: _nextCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'New password')),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: c.danger))),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: _saving ? null : _changePassword, child: const Text('Change password')),
          const Divider(height: 32),
          Text('Two-step sign-in', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TotpSetupScreen())),
                  child: const Text('Set up / re-enroll'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: OutlinedButton(onPressed: _disable2fa, child: const Text('Turn off'))),
            ],
          ),
          const Divider(height: 32),
          OutlinedButton(onPressed: _signOutEverywhere, style: OutlinedButton.styleFrom(foregroundColor: c.danger), child: const Text('Sign out everywhere')),
        ],
      ),
    );
  }
}
