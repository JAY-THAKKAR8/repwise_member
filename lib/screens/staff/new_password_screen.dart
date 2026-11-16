import 'package:flutter/material.dart';
import '../../core/api_error.dart';
import '../../staff_api_client.dart';
import '../../theme.dart';
import '../login_screen.dart';

/// POST /auth/reset — the reset link the email sends is a plain https:// URL
/// with a token; this app has no deep-link handler wired up yet, so the token
/// is entered by hand (copy-paste from the email) rather than opened directly.
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({super.key});
  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _tokenCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _loading = false;
  String? _error;
  bool _done = false;

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      await StaffApiClient.instance.post('/auth/reset', {'token': _tokenCtrl.text.trim(), 'password': _passwordCtrl.text});
      if (mounted) setState(() => _done = true);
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
      appBar: AppBar(title: const Text('New password')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _done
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
                    TextField(controller: _tokenCtrl, autofocus: true, decoration: const InputDecoration(labelText: 'Reset code')),
                    const SizedBox(height: 12),
                    TextField(controller: _passwordCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'New password')),
                    if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: c.danger))),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: (_tokenCtrl.text.trim().length >= 20 && _passwordCtrl.text.length >= 8 && !_loading) ? _submit : null,
                      child: _loading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Set new password'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
