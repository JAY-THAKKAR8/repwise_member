import 'package:flutter/material.dart';
import '../../auth_store.dart';
import '../../core/api_error.dart';
import '../../staff_api_client.dart';
import '../../theme.dart';
import 'staff_home_shell.dart';
import 'staff_session.dart';

/// Shown once a staff user's no-2FA grace period has ended (apps/api's
/// TWOFA_GRACE_DAYS). Displays the TOTP secret as copyable text — this app does
/// NOT generate codes itself, since the point of 2FA is a code from a *separate*
/// device/app (Google Authenticator, Authy, etc).
class TotpSetupScreen extends StatefulWidget {
  const TotpSetupScreen({super.key});
  @override
  State<TotpSetupScreen> createState() => _TotpSetupScreenState();
}

class _TotpSetupScreenState extends State<TotpSetupScreen> {
  String? _secret;
  final _codeCtrl = TextEditingController();
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadSecret();
  }

  Future<void> _loadSecret() async {
    try {
      final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/auth/2fa/setup');
      setState(() => _secret = r['secret'] as String?);
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _enable() async {
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/auth/2fa/enable', {'code': _codeCtrl.text.trim()});
      final token = r['token'] as String?;
      if (token != null) await AuthStore.instance.saveStaffToken(token);
      final me = await StaffApiClient.instance.get<Map<String, dynamic>>('/auth/me');
      StaffSession.instance.hydrate(me);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const StaffHomeShell()));
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
                  if (_secret == null)
                    const Center(child: CircularProgressIndicator())
                  else
                    SelectableText(
                      _secret!,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _codeCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(labelText: '6-digit code', counterText: ''),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(_error!, style: const TextStyle(color: RepwiseColors.danger, fontSize: 13)),
                    ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: (_codeCtrl.text.trim().length == 6 && !_loading) ? _enable : null,
                    child: _loading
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
  }
}
