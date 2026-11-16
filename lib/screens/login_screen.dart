import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api_client.dart';
import '../auth_store.dart';
import '../theme.dart';
import 'home_shell.dart';
import 'staff/staff_login_form.dart';

enum _Step { phone, gymPick, pin }
enum _Role { member, staff }

class GymOption {
  final String gymId;
  final String name;
  final String city;
  GymOption({required this.gymId, required this.name, required this.city});
  factory GymOption.fromJson(Map<String, dynamic> j) => GymOption(gymId: j['gymId'], name: j['name'] ?? '', city: j['city'] ?? '');
}

/// Dark gradient hero (logo, role pill, "Welcome back." headline) with a white
/// card floating over the seam, holding the actual sign-in form — matches the
/// mockup pack's Login screen exactly.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  _Step _step = _Step.phone;
  _Role _role = _Role.member;
  final _phoneCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  List<GymOption> _gyms = [];
  String? _gymId;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    AuthStore.instance.readLastRole().then((role) {
      if (role == 'staff' && mounted) setState(() => _role = _Role.staff);
    });
  }

  Future<void> _submitPhone() async {
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      final r = await ApiClient.instance.post<Map<String, dynamic>>('/resolve-gym', {'phone': _phoneCtrl.text.trim()});
      final gyms = ((r['gyms'] as List?) ?? []).map((e) => GymOption.fromJson(e)).toList();
      if (gyms.isEmpty) {
        setState(() => _error = 'No account found for this number. Ask the front desk to check it was entered correctly.');
      } else if (gyms.length == 1) {
        setState(() {
          _gymId = gyms.first.gymId;
          _step = _Step.pin;
        });
      } else {
        setState(() {
          _gyms = gyms;
          _step = _Step.gymPick;
        });
      }
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _submitPin() async {
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      await ApiClient.instance.post('/login', {'phone': _phoneCtrl.text.trim(), 'gymId': _gymId, 'pin': _pinCtrl.text});
      await AuthStore.instance.saveLastRole('member');
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));
    } on ApiError catch (e) {
      setState(() => _error = e.message);
      if (e.code == 'rate_limited') _pinCtrl.clear();
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _hero(context),
                  Transform.translate(
                    offset: const Offset(0, -28),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(RepwiseRadius.lg),
                          boxShadow: RepwiseShadows.sheet(Theme.of(context).brightness),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SegmentedButton<_Role>(
                              segments: const [
                                ButtonSegment(value: _Role.member, label: Text('Member')),
                                ButtonSegment(value: _Role.staff, label: Text('Staff')),
                              ],
                              selected: {_role},
                              onSelectionChanged: (s) => setState(() => _role = s.first),
                            ),
                            const SizedBox(height: 20),
                            if (_role == _Role.staff) const StaffLoginForm() else ..._buildStep(),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Center(
                      child: Text(
                        'Trouble signing in? Ask your gym owner.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: c.muted, fontSize: 13),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _hero(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 36, 24, 64),
      decoration: const BoxDecoration(gradient: RepwiseGradients.hero),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const RepwiseLogo(size: 52),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: RepwiseColors.lime, borderRadius: BorderRadius.circular(999)),
            child: Text(_role == _Role.staff ? 'Gym staff login' : 'Member sign-in', style: const TextStyle(color: RepwiseColors.plum, fontWeight: FontWeight.w800, fontSize: 13)),
          ),
          const SizedBox(height: 16),
          const Text('Welcome back.', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 38, height: 1.05)),
          const SizedBox(height: 8),
          Text(
            _role == _Role.staff ? 'Use the email your gym owner set up for you.' : 'Your plan, dues and check-ins — on your phone.',
            style: const TextStyle(color: Colors.white70, fontSize: 15),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildStep() {
    switch (_step) {
      case _Step.phone:
        return [
          const Text('Enter the mobile number your gym has on file.', style: TextStyle(color: RepwiseColors.muted)),
          const SizedBox(height: 16),
          TextField(
            controller: _phoneCtrl,
            autofocus: true,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Mobile number', prefixText: '+91 ', counterText: ''),
          ),
          if (_error != null) _errorBanner(_error!),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: (_phoneCtrl.text.trim().length == 10 && !_loading) ? _submitPhone : null,
            child: _loading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Continue →'),
          ),
        ];
      case _Step.gymPick:
        return [
          const Text('This number is registered at more than one gym. Which one?', style: TextStyle(color: RepwiseColors.muted)),
          const SizedBox(height: 16),
          ..._gyms.map(
            (g) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.location_on_outlined, color: RepwiseColors.muted),
                title: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: g.city.isNotEmpty ? Text(g.city) : null,
                trailing: const Icon(Icons.arrow_forward, size: 18, color: RepwiseColors.muted),
                onTap: () => setState(() {
                  _gymId = g.gymId;
                  _step = _Step.pin;
                }),
              ),
            ),
          ),
          TextButton(onPressed: () => setState(() => _step = _Step.phone), child: const Text('← Use a different number')),
        ];
      case _Step.pin:
        return [
          const Text('Enter your 4-digit PIN — the same one you use at the kiosk.', style: TextStyle(color: RepwiseColors.muted)),
          const SizedBox(height: 16),
          TextField(
            controller: _pinCtrl,
            autofocus: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 4,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'PIN', prefixIcon: Icon(Icons.key_outlined), counterText: ''),
          ),
          if (_error != null) _errorBanner(_error!),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: (_pinCtrl.text.length == 4 && !_loading) ? _submitPin : null,
            child: _loading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Sign in →'),
          ),
          TextButton(
            onPressed: () => setState(() {
              _step = _Step.phone;
              _pinCtrl.clear();
              _error = null;
            }),
            child: const Text('← Use a different number'),
          ),
        ];
    }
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
