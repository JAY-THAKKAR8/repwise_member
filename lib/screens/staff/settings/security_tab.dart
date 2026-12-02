import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../auth_store.dart';
import '../../../theme.dart';
import '../../login_screen.dart';
import '../staff_session.dart';
import '../totp_setup_screen.dart';
import 'security_cubit.dart';
import 'security_repository.dart';

/// Change password, 2FA on/off, sign out everywhere — self-service, no gym
/// permission gate (auth.ts /change-password, /2fa/disable, /logout-all).
class SecurityTab extends StatelessWidget {
  final SecurityRepository repository;
  const SecurityTab({super.key, this.repository = const SecurityRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SecurityCubit(repository),
      child: const _SecurityView(),
    );
  }
}

class _SecurityView extends StatefulWidget {
  const _SecurityView();
  @override
  State<_SecurityView> createState() => _SecurityViewState();
}

// Only manages TextEditingController lifecycle (dispose) — never calls
// setState; all real state lives in SecurityCubit.
class _SecurityViewState extends State<_SecurityView> {
  final _currentCtrl = TextEditingController();
  final _nextCtrl = TextEditingController();

  @override
  void dispose() {
    _currentCtrl.dispose();
    _nextCtrl.dispose();
    super.dispose();
  }

  Future<void> _changePassword(BuildContext context) async {
    final cubit = context.read<SecurityCubit>();
    final token = await cubit.changePassword(_currentCtrl.text, _nextCtrl.text);
    if (token != null) {
      await AuthStore.instance.saveStaffToken(token);
      _currentCtrl.clear();
      _nextCtrl.clear();
    }
  }

  Future<void> _disable2fa(BuildContext context) async {
    final cubit = context.read<SecurityCubit>();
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
    await cubit.disable2fa(passwordCtrl.text);
  }

  Future<void> _signOutEverywhere(BuildContext context) async {
    await context.read<SecurityCubit>().logoutAll();
    await AuthStore.instance.clearStaffToken();
    StaffSession.instance.clear();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<SecurityCubit, SecurityState>(
      listenWhen: (prev, next) => (prev.snackbarSuccess != next.snackbarSuccess && next.snackbarSuccess != null) || (prev.snackbarError != next.snackbarError && next.snackbarError != null),
      listener: (context, state) {
        final cubit = context.read<SecurityCubit>();
        if (state.snackbarSuccess != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarSuccess!)));
          cubit.clearSnackbarSuccess();
        }
        if (state.snackbarError != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
          cubit.clearSnackbarError();
        }
      },
      builder: (context, state) {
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
              if (state.error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(state.error!, style: TextStyle(color: c.danger))),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: state.saving ? null : () => _changePassword(context), child: const Text('Change password')),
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
                  Expanded(child: OutlinedButton(onPressed: () => _disable2fa(context), child: const Text('Turn off'))),
                ],
              ),
              const Divider(height: 32),
              OutlinedButton(onPressed: () => _signOutEverywhere(context), style: OutlinedButton.styleFrom(foregroundColor: c.danger), child: const Text('Sign out everywhere')),
            ],
          ),
        );
      },
    );
  }
}
