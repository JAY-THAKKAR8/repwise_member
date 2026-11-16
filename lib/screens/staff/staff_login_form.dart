import 'package:flutter/material.dart';
import '../../auth_store.dart';
import '../../core/api_error.dart';
import '../../core/app_config.dart';
import '../../staff_api_client.dart';
import '../../theme.dart';
import 'forgot_password_screen.dart';
import 'staff_home_shell.dart';
import 'staff_session.dart';
import 'totp_setup_screen.dart';

/// Email + password (+ TOTP code) sign-in for gym staff (owner/manager/receptionist/
/// trainer) — a different backend auth system than member phone+PIN login
/// (POST /api/auth/login vs /api/member/login). See apps/api/src/routes/auth.ts.
class StaffLoginForm extends StatefulWidget {
  const StaffLoginForm({super.key});
  @override
  State<StaffLoginForm> createState() => _StaffLoginFormState();
}

class _StaffLoginFormState extends State<StaffLoginForm> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  bool _needsCode = false;
  bool _remember = true;
  bool _obscure = true;
  String? _error;
  bool _loading = false;

  bool get _canSubmit =>
      _emailCtrl.text.trim().isNotEmpty && _passwordCtrl.text.isNotEmpty && (!_needsCode || _codeCtrl.text.trim().length == 6);

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      final body = <String, dynamic>{'email': _emailCtrl.text.trim(), 'password': _passwordCtrl.text, 'remember': _remember};
      if (_needsCode) body['code'] = _codeCtrl.text.trim();
      final headers = AppConfig.mobileAppKey.isNotEmpty ? {'X-Mobile-App-Key': AppConfig.mobileAppKey} : null;
      final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/auth/login', body, headers);
      final token = r['token'] as String?;
      if (token != null) await AuthStore.instance.saveStaffToken(token);
      await AuthStore.instance.saveLastRole('staff');
      final me = await StaffApiClient.instance.get<Map<String, dynamic>>('/auth/me');
      StaffSession.instance.hydrate(me);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const StaffHomeShell()));
    } on ApiError catch (e) {
      if (e.code == 'otp_required') {
        setState(() => _needsCode = true);
      } else if (e.code == 'totp_setup_required') {
        final setupToken = e.data['setupToken'] as String?;
        if (setupToken != null) await AuthStore.instance.saveStaffToken(setupToken);
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TotpSetupScreen()));
      } else {
        setState(() => _error = e.message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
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
          onChanged: (_) => setState(() {}),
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
          obscureText: _obscure,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: '••••••••',
            suffixIcon: IconButton(icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => _obscure = !_obscure)),
          ),
        ),
        if (_needsCode) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _codeCtrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: '6-digit code', counterText: ''),
          ),
        ],
        const SizedBox(height: 12),
        InkWell(
          onTap: () => setState(() => _remember = !_remember),
          child: Row(
            children: [
              Checkbox(value: _remember, onChanged: (v) => setState(() => _remember = v ?? true)),
              const SizedBox(width: 4),
              const Expanded(child: Text('Keep me signed in on this device')),
            ],
          ),
        ),
        if (_error != null) _errorBanner(_error!),
        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: (_canSubmit && !_loading) ? _submit : null,
          child: _loading
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Sign in →'),
        ),
      ],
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
