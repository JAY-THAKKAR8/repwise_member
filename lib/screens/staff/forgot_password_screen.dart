import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../theme.dart';
import 'forgot_password_cubit.dart';
import 'forgot_password_repository.dart';
import 'new_password_screen.dart';

/// POST /auth/forgot — emails a reset link. Response is deliberately generic
/// either way (no email enumeration), so the UI always shows the same success
/// state regardless of whether the address exists.
class ForgotPasswordScreen extends StatelessWidget {
  final ForgotPasswordRepository repository;
  const ForgotPasswordScreen({super.key, this.repository = const ForgotPasswordRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ForgotPasswordCubit(repository),
      child: const _ForgotPasswordView(),
    );
  }
}

class _ForgotPasswordView extends StatefulWidget {
  const _ForgotPasswordView();
  @override
  State<_ForgotPasswordView> createState() => _ForgotPasswordViewState();
}

// Only manages TextEditingController lifecycle — never calls setState.
class _ForgotPasswordViewState extends State<_ForgotPasswordView> {
  final _emailCtrl = TextEditingController();

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<ForgotPasswordCubit, ForgotPasswordState>(
      builder: (context, state) {
        final cubit = context.read<ForgotPasswordCubit>();
        return Scaffold(
          appBar: AppBar(title: const Text('Forgot password')),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: state.sent
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.mark_email_read_outlined, color: c.accent, size: 40),
                        const SizedBox(height: 16),
                        const Text('Check your email', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        Text('If an account exists for ${state.email.trim()}, a reset link is on its way. Open it on this phone to continue.', style: TextStyle(color: c.muted)),
                        const SizedBox(height: 20),
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NewPasswordScreen())),
                          child: const Text('I have a reset code'),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Use the email your gym owner set up for you.', style: TextStyle(color: RepwiseColors.muted)),
                        const SizedBox(height: 16),
                        TextField(controller: _emailCtrl, autofocus: true, keyboardType: TextInputType.emailAddress, onChanged: cubit.setEmail, decoration: const InputDecoration(labelText: 'Email')),
                        if (state.error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(state.error!, style: TextStyle(color: c.danger))),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: (state.email.trim().isNotEmpty && !state.loading) ? cubit.send : null,
                          child: state.loading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Send reset link'),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}
