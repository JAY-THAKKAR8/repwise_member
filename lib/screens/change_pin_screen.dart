import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api_client.dart';
import '../theme.dart';
import '../widgets/common.dart';

bool _looksWeak(String pin) {
  if (RegExp(r'^(\d)\1{3}$').hasMatch(pin)) return true;
  return const ['1234', '4321', '0123', '9876', '1212', '2121', '1122', '2580'].contains(pin);
}

class ChangePinScreen extends StatefulWidget {
  const ChangePinScreen({super.key});
  @override
  State<ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends State<ChangePinScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  bool _saving = false;

  Future<void> _submit() async {
    setState(() => _error = null);
    if (_next.text != _confirm.text) {
      setState(() => _error = 'New PIN and confirmation do not match.');
      return;
    }
    if (_looksWeak(_next.text)) {
      setState(() => _error = 'Choose a PIN that is not easy to guess (no repeated or sequential digits).');
      return;
    }
    setState(() => _saving = true);
    try {
      await ApiClient.instance.post('/change-pin', {'currentPin': _current.text, 'newPin': _next.text});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN changed. Use it next time you sign in or check in at the kiosk.')));
      _current.clear();
      _next.clear();
      _confirm.clear();
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _pinField(String label, TextEditingController c, {bool autofocus = false}) {
    return TextField(
      controller: c,
      autofocus: autofocus,
      obscureText: true,
      keyboardType: TextInputType.number,
      maxLength: 4,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(labelText: label, prefixIcon: const Icon(Icons.key_outlined), counterText: ''),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canSave = _current.text.length == 4 && _next.text.length == 4 && _confirm.text.length == 4;
    return Scaffold(
      appBar: AppBar(title: const Text('Change your PIN')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Panel(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('This is the same PIN you use to check in at the kiosk.', style: TextStyle(color: RepwiseColors.muted, fontSize: 13)),
                    const SizedBox(height: 16),
                    _pinField('Current PIN', _current, autofocus: true),
                    const SizedBox(height: 12),
                    _pinField('New PIN', _next),
                    const SizedBox(height: 12),
                    _pinField('Confirm new PIN', _confirm),
                    if (_error != null) ErrorBanner(_error!),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: canSave && !_saving ? _submit : null,
                      child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save new PIN'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
