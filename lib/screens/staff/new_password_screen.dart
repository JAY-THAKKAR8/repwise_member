import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../theme.dart';
import '../login_screen.dart';
import 'new_password_cubit.dart';
import 'new_password_repository.dart';

/// POST /auth/reset — the reset link the email sends is a plain https:// URL
/// with a token; this app has no deep-link handler wired up yet, so the token
/// is entered by hand (copy-paste from the email) rather than opened directly.
class NewPasswordScreen extends StatelessWidget {
  final NewPasswordRepository repository;
  const NewPasswordScreen({super.key, this.repository = const NewPasswordRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NewPasswordCubit(repository),
      child: const _NewPasswordView(),
    );
  }
}

class _NewPasswordView extends StatefulWidget {
  const _NewPasswordView();
  @override
  State<_NewPasswordView> createState() => _NewPasswordViewState();
}

// Only manages TextEditingController lifecycle — never calls setState.
class _NewPasswordViewState extends State<_NewPasswordView> {
  final _tokenCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  @override
  void dispose() {
    _tokenCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<NewPasswordCubit, NewPasswordState>(
      builder: (context, state) {
        final cubit = context.read<NewPasswordCubit>();
        return Scaffold(
          appBar: AppBar(title: const Text('New password')),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: state.done
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.check_circle, color: c.ok, size: 40),
                        const SizedBox(height: 16),
                        const Text('Password updated', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        Text('Sign in with your new password.', style: TextStyle(color: c.muted)),
                        const SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: () => Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false),
                          child: const Text('Back to sign in'),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Paste the reset code from the link in your email, then choose a new password.', style: TextStyle(color: RepwiseColors.muted)),
                        const SizedBox(height: 16),
                        TextField(controller: _tokenCtrl, autofocus: true, onChanged: cubit.setToken, decoration: const InputDecoration(labelText: 'Reset code')),
                        const SizedBox(height: 12),
                        TextField(controller: _passwordCtrl, obscureText: true, onChanged: cubit.setPassword, decoration: const InputDecoration(labelText: 'New password')),
                        if (state.error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(state.error!, style: TextStyle(color: c.danger))),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: (state.token.trim().length >= 20 && state.password.length >= 8 && !state.loading) ? cubit.submit : null,
                          child: state.loading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Set new password'),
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
