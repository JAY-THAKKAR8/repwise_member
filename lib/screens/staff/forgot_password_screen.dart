import 'package:flutter/material.dart';
import '../../core/api_error.dart';
import '../../staff_api_client.dart';
import '../../theme.dart';
import 'new_password_screen.dart';

/// POST /auth/forgot — emails a reset link. Response is deliberately generic
/// either way (no email enumeration), so the UI always shows the same success
/// state regardless of whether the address exists.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  bool _sent = false;
  bool _loading = false;
  String? _error;

  Future<void> _send() async {
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      await StaffApiClient.instance.post('/auth/forgot', {'email': _emailCtrl.text.trim()});
      if (mounted) setState(() => _sent = true);
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot password')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _sent
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.mark_email_read_outlined, color: c.accent, size: 40),
                    const SizedBox(height: 16),
                    const Text('Check your email', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text('If an account exists for ${_emailCtrl.text.trim()}, a reset link is on its way. Open it on this phone to continue.', style: TextStyle(color: c.muted)),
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
                    TextField(controller: _emailCtrl, autofocus: true, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
                    if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: c.danger))),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: (_emailCtrl.text.trim().isNotEmpty && !_loading) ? _send : null,
                      child: _loading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Send reset link'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
