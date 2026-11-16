import 'dart:async';
import 'package:flutter/material.dart';
import '../../../auth_store.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../login_screen.dart';
import '../staff_session.dart';

enum _Step { phone, pin, done }

/// "Hand the tablet to the front desk" mode (auth.ts /kiosk-start, /kiosk-exit,
/// checkin.ts POST /checkin + /checkin/checkout) — mirrors the mockup: a full
/// dark-gradient takeover, lime "Self check-in online" pill, mobile-number then
/// 4-digit-PIN keypad, and a result/checkout-confirm screen. Swaps the stored
/// token for a kiosk-scoped one that can only check members in — exiting always
/// signs the device out entirely, matching the server's intent.
class KioskScreen extends StatefulWidget {
  const KioskScreen({super.key});
  @override
  State<KioskScreen> createState() => _KioskScreenState();
}

class _KioskScreenState extends State<KioskScreen> {
  bool _starting = true;
  String? _startError;

  _Step _step = _Step.phone;
  String _phone = '';
  String _pin = '';
  String _error = '';
  bool _submitting = false;

  Map<String, dynamic>? _result;
  Map<String, dynamic>? _checkoutPrompt;
  Map<String, dynamic>? _checkoutDone;
  Timer? _resetTimer;
  int _countdown = 0;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    final branches = StaffSession.instance.branches;
    String? branchId = StaffSession.instance.selectedBranchId.value;
    if (branchId == null && branches.length == 1) branchId = branches.first.branchId;
    if (branchId == null && branches.length > 1) {
      branchId = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (context) => SimpleDialog(
          title: const Text('Which branch is this kiosk for?'),
          children: branches.map((b) => SimpleDialogOption(onPressed: () => Navigator.pop(context, b.branchId), child: Text(b.name))).toList(),
        ),
      );
    }
    if (branchId == null) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    try {
      final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/auth/kiosk-start', {'branchId': branchId});
      final token = r['token'] as String?;
      if (token != null) await AuthStore.instance.saveStaffToken(token);
      if (mounted) setState(() => _starting = false);
    } on ApiError catch (e) {
      if (mounted) setState(() => _startError = e.message);
    }
  }

  void _restart() {
    _resetTimer?.cancel();
    _countdownTimer?.cancel();
    setState(() {
      _step = _Step.phone;
      _phone = '';
      _pin = '';
      _error = '';
      _result = null;
      _checkoutPrompt = null;
      _checkoutDone = null;
    });
  }

  void _scheduleRestart(int seconds) {
    _countdown = seconds;
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _countdown = (_countdown - 1).clamp(0, seconds));
    });
    _resetTimer?.cancel();
    _resetTimer = Timer(Duration(seconds: seconds), _restart);
  }

  void _press(String k) {
    if (_step == _Step.done) return;
    setState(() {
      _error = '';
      if (k == 'clear') {
        if (_step == _Step.phone) {
          _phone = '';
        } else {
          _pin = '';
        }
        return;
      }
      if (k == 'del') {
        if (_step == _Step.phone) {
          _phone = _phone.isEmpty ? '' : _phone.substring(0, _phone.length - 1);
        } else {
          _pin = _pin.isEmpty ? '' : _pin.substring(0, _pin.length - 1);
        }
        return;
      }
      if (_step == _Step.phone) {
        if (_phone.length < 10) _phone += k;
      } else {
        if (_pin.length < 4) _pin += k;
      }
    });
    if (_step == _Step.pin && _pin.length == 4) _submit();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/checkin', {'code': _phone, 'pin': _pin, 'method': 'pin'});
      if (!mounted) return;
      if (r['action'] == 'checkout_confirm') {
        setState(() {
          _step = _Step.done;
          _checkoutPrompt = r;
        });
      } else {
        final allowed = r['result'] == 'allowed';
        setState(() {
          _step = _Step.done;
          _result = r;
        });
        _scheduleRestart(allowed ? 5 : 9);
      }
    } on ApiError catch (e) {
      setState(() {
        _error = e.message;
        _pin = '';
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _confirmCheckout(String confirmToken) async {
    try {
      final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/checkin/checkout', {'confirmToken': confirmToken});
      if (!mounted) return;
      setState(() {
        _checkoutPrompt = null;
        _checkoutDone = r;
      });
      _scheduleRestart(5);
    } on ApiError catch (e) {
      _restart();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _exit() async {
    final pinCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Exit kiosk mode'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('This signs the device out. Staff sign back in with their own account.'),
            const SizedBox(height: 12),
            TextField(controller: pinCtrl, keyboardType: TextInputType.number, maxLength: 4, obscureText: true, decoration: const InputDecoration(labelText: 'Exit PIN (if set)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Exit')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await StaffApiClient.instance.post('/auth/kiosk-exit', {'pin': pinCtrl.text.trim()});
      await AuthStore.instance.clearStaffToken();
      StaffSession.instance.clear();
      if (mounted) Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_starting) {
      return Scaffold(
        backgroundColor: RepwiseColors.plum,
        body: Center(child: _startError != null ? Text(_startError!, style: const TextStyle(color: Colors.white)) : const CircularProgressIndicator(color: RepwiseColors.lime)),
      );
    }
    return PopScope(
      canPop: false,
      child: Container(
        decoration: const BoxDecoration(gradient: RepwiseGradients.hero),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              children: [
                Row(children: [
                  const RepwiseLogo(size: 40),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _exit,
                    child: Container(width: 44, height: 44, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.close, color: Colors.white)),
                  ),
                ]),
                Expanded(child: SingleChildScrollView(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: _content(context))))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    if (_step == _Step.done) {
      if (_checkoutPrompt != null) return _checkoutPromptView(_checkoutPrompt!);
      if (_checkoutDone != null) return _checkoutDoneView(_checkoutDone!);
      if (_result != null) return _resultView(_result!);
    }
    return _keypadView(context);
  }

  Widget _keypadView(BuildContext context) {
    final gymName = StaffSession.instance.gym?.name ?? 'your gym';
    final isPin = _step == _Step.pin;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: RepwiseColors.lime, borderRadius: BorderRadius.circular(999)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 6, height: 6, decoration: const BoxDecoration(color: RepwiseColors.plum, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            const Text('Self check-in online', style: TextStyle(color: RepwiseColors.plum, fontWeight: FontWeight.w800, fontSize: 13)),
          ]),
        ),
        const SizedBox(height: 20),
        Text('Welcome to $gymName', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900, height: 1.15)),
        const SizedBox(height: 10),
        Text(isPin ? 'Enter your 4-digit check-in PIN' : 'Enter your mobile number', style: const TextStyle(color: Colors.white70, fontSize: 15)),
        const SizedBox(height: 20),
        if (isPin)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(4, (i) {
              final filled = _pin.length > i;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 10),
                width: 20,
                height: 20,
                decoration: BoxDecoration(color: filled ? RepwiseColors.lime : Colors.transparent, shape: BoxShape.circle, border: Border.all(color: filled ? RepwiseColors.lime : Colors.white38, width: 2)),
              );
            }),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(RepwiseRadius.md)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)), child: const Text('+91', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
              const SizedBox(width: 10),
              Text(
                _phone.isEmpty ? '98765 43210' : (_phone.length > 5 ? '${_phone.substring(0, 5)} ${_phone.substring(5)}' : _phone),
                style: TextStyle(color: _phone.isEmpty ? Colors.white38 : Colors.white, fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: 1),
              ),
            ]),
          ),
        SizedBox(height: 20, child: _error.isNotEmpty ? Text(_error, style: const TextStyle(color: Color(0xFFFF8A98), fontWeight: FontWeight.w700)) : null),
        const SizedBox(height: 8),
        _keypad(isPin),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: RepwiseColors.lime, foregroundColor: RepwiseColors.plum, disabledBackgroundColor: Colors.white24, padding: const EdgeInsets.symmetric(vertical: 18), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999))),
            onPressed: isPin ? (_pin.length == 4 && !_submitting ? _submit : null) : (_phone.length == 10 ? () => setState(() => _step = _Step.pin) : null),
            child: _submitting
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: RepwiseColors.plum))
                : Text(isPin ? 'Check in' : 'Continue', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          ),
        ),
        const SizedBox(height: 20),
        const Text('Kiosk session · check-ins only · forgot PIN? ask the desk', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 12.5)),
      ],
    );
  }

  Widget _keypad(bool isPin) {
    Widget key(String label, VoidCallback onTap, {Widget? child}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: InkWell(
              borderRadius: BorderRadius.circular(RepwiseRadius.md),
              onTap: onTap,
              child: Container(
                height: 64,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(RepwiseRadius.md)),
                alignment: Alignment.center,
                child: child ?? Text(label, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        );
    return Column(
      children: [
        Row(children: [key('1', () => _press('1')), key('2', () => _press('2')), key('3', () => _press('3'))]),
        Row(children: [key('4', () => _press('4')), key('5', () => _press('5')), key('6', () => _press('6'))]),
        Row(children: [key('7', () => _press('7')), key('8', () => _press('8')), key('9', () => _press('9'))]),
        Row(children: [
          key('CLEAR', () => _press('clear'), child: const Text('CLEAR', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 1))),
          key('0', () => _press('0')),
          key('del', () => _press('del'), child: const Icon(Icons.backspace_outlined, color: Colors.white, size: 22)),
        ]),
      ],
    );
  }

  Widget _resultView(Map<String, dynamic> r) {
    final member = (r['member'] as Map).cast<String, dynamic>();
    final allowed = r['result'] == 'allowed';
    final current = (member['current'] as Map?)?.cast<String, dynamic>();
    final dueOutstanding = member['dueOutstanding'] == true;
    return Column(
      children: [
        const SizedBox(height: 40),
        Icon(allowed ? Icons.lock_open : Icons.shield_outlined, color: allowed ? RepwiseColors.lime : const Color(0xFFFF8A98), size: 64),
        const SizedBox(height: 16),
        Text(allowed ? 'ACCESS GRANTED' : 'PLEASE SEE THE FRONT DESK', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
        const SizedBox(height: 8),
        Text(member['name']?.toString() ?? '', style: const TextStyle(color: Colors.white70, fontSize: 18, fontWeight: FontWeight.w700)),
        if (current != null && allowed) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${current['planName'] ?? ''} · ${member['daysLeft'] != null ? '${member['daysLeft']}d left' : ''}', style: const TextStyle(color: Colors.white54))),
        if (!allowed) Padding(padding: const EdgeInsets.only(top: 4), child: Text(r['reason']?.toString() ?? '', style: const TextStyle(color: Colors.white54))),
        if (dueOutstanding)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(RepwiseRadius.md)),
              child: Text(member['due'] != null ? 'Renewal pending — ${inr((member['due'] as num) / 100)}' : 'Renewal pending — see the front desk', style: const TextStyle(color: Colors.white)),
            ),
          ),
        const SizedBox(height: 28),
        Text('Next person in ${_countdown}s', style: const TextStyle(color: Colors.white38)),
        TextButton(onPressed: _restart, child: const Text('Next person', style: TextStyle(color: RepwiseColors.lime, fontWeight: FontWeight.w700))),
      ],
    );
  }

  Widget _checkoutPromptView(Map<String, dynamic> p) {
    final member = (p['member'] as Map).cast<String, dynamic>();
    return Column(
      children: [
        const SizedBox(height: 40),
        const Icon(Icons.logout, color: Colors.white, size: 48),
        const SizedBox(height: 16),
        Text('Check out ${member['name'] ?? ''}?', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('In at ${formatTime(p['inAt'] as String?)} · ${p['minutes'] ?? 0} min so far', style: const TextStyle(color: Colors.white54)),
        const SizedBox(height: 24),
        Row(children: [
          Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white38), padding: const EdgeInsets.symmetric(vertical: 16)), onPressed: _restart, child: const Text('Cancel'))),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: RepwiseColors.lime, foregroundColor: RepwiseColors.plum, padding: const EdgeInsets.symmetric(vertical: 16)),
              onPressed: () => _confirmCheckout(p['confirmToken'].toString()),
              child: const Text('Check out', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ]),
      ],
    );
  }

  Widget _checkoutDoneView(Map<String, dynamic> d) {
    final member = (d['member'] as Map).cast<String, dynamic>();
    return Column(
      children: [
        const SizedBox(height: 40),
        const Icon(Icons.check_circle_outline, color: RepwiseColors.lime, size: 56),
        const SizedBox(height: 16),
        Text('Checked out', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('${member['name'] ?? ''} · ${d['minutes'] ?? 0} min', style: const TextStyle(color: Colors.white54)),
        const SizedBox(height: 28),
        Text('Next person in ${_countdown}s', style: const TextStyle(color: Colors.white38)),
        TextButton(onPressed: _restart, child: const Text('Next person', style: TextStyle(color: RepwiseColors.lime, fontWeight: FontWeight.w700))),
      ],
    );
  }
}
