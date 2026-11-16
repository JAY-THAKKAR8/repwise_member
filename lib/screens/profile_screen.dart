import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api_client.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'change_pin_screen.dart';
import 'login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _saving = false;

  final _email = TextEditingController();
  final _emergencyName = TextEditingController();
  final _emergencyPhone = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await ApiClient.instance.get<Map<String, dynamic>>('/me');
      if (!mounted) return;
      final member = res['member'] as Map<String, dynamic>;
      setState(() {
        _data = res;
        _email.text = member['email'] ?? '';
        _emergencyName.text = member['emergencyName'] ?? '';
        _emergencyPhone.text = member['emergencyPhone'] ?? '';
        _error = null;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ApiClient.instance.patch('/profile', {
        'email': _email.text.trim(),
        'emergencyName': _emergencyName.text.trim(),
        'emergencyPhone': _emergencyPhone.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated.')));
      _load();
    } on ApiError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _logout() async {
    try {
      await ApiClient.instance.post('/logout');
    } catch (_) {
      // Session may already be gone server-side — clear local cookies and move on regardless.
    }
    await ApiClient.instance.clearSession();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    if (_data == null) {
      return Scaffold(body: _error != null ? Center(child: ErrorBanner(_error!)) : const Center(child: CircularProgressIndicator()));
    }
    final member = _data!['member'] as Map<String, dynamic>;
    final branch = _data!['branch'] as Map<String, dynamic>?;

    return PortalScaffold(
      title: 'Profile',
      subtitle: '${member['name']} · ${member['code']}',
      onRefresh: _load,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Panel(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Contact details', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  const SizedBox(height: 14),
                  TextField(
                    enabled: false,
                    controller: TextEditingController(text: phoneIN(member['phone'] ?? '')),
                    decoration: const InputDecoration(labelText: 'Mobile number', helperText: 'Contact the front desk to change this.'),
                  ),
                  const SizedBox(height: 12),
                  TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', hintText: 'you@example.com')),
                  const SizedBox(height: 12),
                  TextField(controller: _emergencyName, decoration: const InputDecoration(labelText: 'Emergency contact name')),
                  const SizedBox(height: 12),
                  TextField(controller: _emergencyPhone, decoration: const InputDecoration(labelText: 'Emergency contact phone')),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _saving ? null : _save,
                    child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save changes'),
                  ),
                ],
              ),
            ),
          ),
          Panel(
            child: ListTile(
              leading: const Icon(Icons.key_outlined, color: RepwiseColors.muted),
              title: const Text('Change PIN', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChangePinScreen())),
            ),
          ),
          if (branch != null && (branch['phone'] as String? ?? '').isNotEmpty)
            Panel(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Need help?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          icon: const Icon(Icons.call_outlined, size: 16),
                          label: Text('Call ${branch['name']}'),
                          onPressed: () => launchUrl(Uri.parse('tel:${branch['phone']}')),
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.chat_bubble_outline, size: 16),
                          label: const Text('WhatsApp'),
                          onPressed: () => launchUrl(
                            Uri.parse('https://wa.me/${branch['phone']}?text=${Uri.encodeComponent("Hi, I'm ${member['name']} (${member['code']}). ")}'),
                            mode: LaunchMode.externalApplication,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout, size: 16, color: RepwiseColors.danger),
              label: const Text('Sign out', style: TextStyle(color: RepwiseColors.danger)),
              style: OutlinedButton.styleFrom(side: const BorderSide(color: RepwiseColors.dangerSoft)),
            ),
          ),
        ],
      ),
    );
  }
}
