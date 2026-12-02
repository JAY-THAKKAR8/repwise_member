import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../theme.dart';
import 'forgot_password_screen.dart';
import 'staff_home_shell.dart';
import 'staff_login_cubit.dart';
import 'staff_login_repository.dart';
import 'totp_setup_screen.dart';

/// Email + password (+ TOTP code) sign-in for gym staff (owner/manager/receptionist/
/// trainer) — a different backend auth system than member phone+PIN login
/// (POST /api/auth/login vs /api/member/login). See apps/api/src/routes/auth.ts.
class StaffLoginForm extends StatelessWidget {
  final StaffLoginRepository repository;
  const StaffLoginForm({super.key, this.repository = const StaffLoginRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoginCubit(repository),
      child: const _StaffLoginView(),
    );
  }
}

class _StaffLoginView extends StatefulWidget {
  const _StaffLoginView();
  @override
  State<_StaffLoginView> createState() => _StaffLoginViewState();
}

// Only manages TextEditingController lifecycle (dispose) — never calls
// setState; all real state lives in LoginCubit.
class _StaffLoginViewState extends State<_StaffLoginView> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(BuildContext context) async {
    final cubit = context.read<LoginCubit>();
    final outcome = await cubit.submit();
    if (!mounted) return;
    switch (outcome) {
      case LoginOutcome.success:
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const StaffHomeShell()));
      case LoginOutcome.totpSetupRequired:
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TotpSetupScreen()));
      case LoginOutcome.needsCode:
      case LoginOutcome.failed:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<LoginCubit, LoginState>(
      builder: (context, state) {
        final cubit = context.read<LoginCubit>();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Email', style: TextStyle(fontWeight: FontWeight.w700, color: c.ink2)),
            const SizedBox(height: 6),
            TextField(
              controller: _emailCtrl,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              onChanged: cubit.setEmail,
              decoration: const InputDecoration(hintText: 'desk@yourgym.in'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: Text('Password', style: TextStyle(fontWeight: FontWeight.w700, color: c.ink2))),
                TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ForgotPasswordScreen())),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  child: const Text('Forgot password?'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _passwordCtrl,
              obscureText: state.obscure,
              onChanged: cubit.setPassword,
              decoration: InputDecoration(
                hintText: '••••••••',
                suffixIcon: IconButton(icon: Icon(state.obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: cubit.toggleObscure),
              ),
            ),
            if (state.needsCode) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _codeCtrl,
                autofocus: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                onChanged: cubit.setCode,
                decoration: const InputDecoration(labelText: '6-digit code', counterText: ''),
              ),
            ],
            const SizedBox(height: 12),
            InkWell(
              onTap: () => cubit.setRemember(!state.remember),
              child: Row(
                children: [
                  Checkbox(value: state.remember, onChanged: (v) => cubit.setRemember(v ?? true)),
                  const SizedBox(width: 4),
                  const Expanded(child: Text('Keep me signed in on this device')),
                ],
              ),
            ),
            if (state.error != null) _errorBanner(state.error!),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: (state.canSubmit && !state.loading) ? () => _submit(context) : null,
              child: state.loading
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Sign in →'),
            ),
          ],
        );
      },
    );
  }

  Widget _errorBanner(String message) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: RepwiseColors.dangerSoft, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
          child: Text(message, style: const TextStyle(color: RepwiseColors.danger, fontSize: 13)),
        ),
      );
}
