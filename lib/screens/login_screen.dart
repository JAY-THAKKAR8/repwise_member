import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../theme.dart';
import 'home_shell.dart';
import 'member_login_cubit.dart';
import 'member_login_repository.dart';
import 'staff/staff_login_form.dart';

/// Dark gradient hero (logo, role pill, "Welcome back." headline) with a white
/// card floating over the seam, holding the actual sign-in form — matches the
/// mockup pack's Login screen exactly.
class LoginScreen extends StatelessWidget {
  final MemberLoginRepository repository;
  const LoginScreen({super.key, this.repository = const MemberLoginRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => MemberLoginCubit(repository)..loadLastRole(),
      child: const _LoginView(),
    );
  }
}

class _LoginView extends StatefulWidget {
  const _LoginView();
  @override
  State<_LoginView> createState() => _LoginViewState();
}

// Only manages TextEditingController lifecycle (dispose) — never calls
// setState; all real state lives in MemberLoginCubit.
class _LoginViewState extends State<_LoginView> {
  final _phoneCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitPin(BuildContext context) async {
    final cubit = context.read<MemberLoginCubit>();
    final outcome = await cubit.submitPin();
    if (outcome == SubmitPinOutcome.rateLimited) _pinCtrl.clear();
    if (outcome != SubmitPinOutcome.success || !mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<MemberLoginCubit, MemberLoginState>(
      builder: (context, state) {
        final cubit = context.read<MemberLoginCubit>();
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
                      _hero(context, state),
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
                                SegmentedButton<Role>(
                                  segments: const [
                                    ButtonSegment(value: Role.member, label: Text('Member')),
                                    ButtonSegment(value: Role.staff, label: Text('Staff')),
                                  ],
                                  selected: {state.role},
                                  onSelectionChanged: (s) => cubit.setRole(s.first),
                                ),
                                const SizedBox(height: 20),
                                if (state.role == Role.staff) const StaffLoginForm() else ..._buildStep(context, state, cubit),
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
      },
    );
  }

  Widget _hero(BuildContext context, MemberLoginState state) {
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
            child: Text(state.role == Role.staff ? 'Gym staff login' : 'Member sign-in', style: const TextStyle(color: RepwiseColors.plum, fontWeight: FontWeight.w800, fontSize: 13)),
          ),
          const SizedBox(height: 16),
          const Text('Welcome back.', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 38, height: 1.05)),
          const SizedBox(height: 8),
          Text(
            state.role == Role.staff ? 'Use the email your gym owner set up for you.' : 'Your plan, dues and check-ins — on your phone.',
            style: const TextStyle(color: Colors.white70, fontSize: 15),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildStep(BuildContext context, MemberLoginState state, MemberLoginCubit cubit) {
    switch (state.step) {
      case LoginStep.phone:
        return [
          const Text('Enter the mobile number your gym has on file.', style: TextStyle(color: RepwiseColors.muted)),
          const SizedBox(height: 16),
          TextField(
            controller: _phoneCtrl,
            autofocus: true,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: cubit.setPhone,
            decoration: const InputDecoration(labelText: 'Mobile number', prefixText: '+91 ', counterText: ''),
          ),
          if (state.error != null) _errorBanner(state.error!),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: (state.phone.trim().length == 10 && !state.loading) ? cubit.submitPhone : null,
            child: state.loading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Continue →'),
          ),
        ];
      case LoginStep.gymPick:
        return [
          const Text('This number is registered at more than one gym. Which one?', style: TextStyle(color: RepwiseColors.muted)),
          const SizedBox(height: 16),
          ...state.gyms.map(
            (g) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.location_on_outlined, color: RepwiseColors.muted),
                title: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: g.city.isNotEmpty ? Text(g.city) : null,
                trailing: const Icon(Icons.arrow_forward, size: 18, color: RepwiseColors.muted),
                onTap: () => cubit.pickGym(g.gymId),
              ),
            ),
          ),
          TextButton(onPressed: cubit.backToPhone, child: const Text('← Use a different number')),
        ];
      case LoginStep.pin:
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
            onChanged: cubit.setPin,
            decoration: const InputDecoration(labelText: 'PIN', prefixIcon: Icon(Icons.key_outlined), counterText: ''),
          ),
          if (state.error != null) _errorBanner(state.error!),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: (state.pin.length == 4 && !state.loading) ? () => _submitPin(context) : null,
            child: state.loading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Sign in →'),
          ),
          TextButton(
            onPressed: () {
              _pinCtrl.clear();
              cubit.backToPhone();
            },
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
