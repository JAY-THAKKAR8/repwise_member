import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../theme.dart';
import 'staff_home_shell.dart';
import 'totp_setup_cubit.dart';
import 'totp_setup_repository.dart';

/// Shown once a staff user's no-2FA grace period has ended (apps/api's
/// TWOFA_GRACE_DAYS). Displays the TOTP secret as copyable text — this app does
/// NOT generate codes itself, since the point of 2FA is a code from a *separate*
/// device/app (Google Authenticator, Authy, etc).
class TotpSetupScreen extends StatelessWidget {
  final TotpSetupRepository repository;
  const TotpSetupScreen({super.key, this.repository = const TotpSetupRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => TotpSetupCubit(repository)..loadSecret(),
      child: const _TotpSetupView(),
    );
  }
}

class _TotpSetupView extends StatefulWidget {
  const _TotpSetupView();
  @override
  State<_TotpSetupView> createState() => _TotpSetupViewState();
}

// Only manages TextEditingController lifecycle — never calls setState.
class _TotpSetupViewState extends State<_TotpSetupView> {
  final _codeCtrl = TextEditingController();

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _enable(BuildContext context) async {
    final cubit = context.read<TotpSetupCubit>();
    await cubit.enable();
    if (!mounted || !cubit.state.enabled) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const StaffHomeShell()));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TotpSetupCubit, TotpSetupState>(
      builder: (context, state) {
        final cubit = context.read<TotpSetupCubit>();
        return Scaffold(
          appBar: AppBar(title: const Text('Set up two-step sign-in')),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Your gym requires two-step sign-in. Add this key to Google Authenticator, Authy, or your '
                        'preferred authenticator app, then enter the 6-digit code it shows.',
                        style: TextStyle(color: RepwiseColors.muted),
                      ),
                      const SizedBox(height: 20),
                      if (state.secret == null)
                        const Center(child: CircularProgressIndicator())
                      else
                        SelectableText(
                          state.secret!,
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _codeCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        onChanged: cubit.setCode,
                        decoration: const InputDecoration(labelText: '6-digit code', counterText: ''),
                      ),
                      if (state.error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(state.error!, style: const TextStyle(color: RepwiseColors.danger, fontSize: 13)),
                        ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: (state.code.trim().length == 6 && !state.loading) ? () => _enable(context) : null,
                        child: state.loading
                            ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Text('Turn on & continue →'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
