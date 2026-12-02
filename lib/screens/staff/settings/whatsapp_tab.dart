import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../theme.dart';
import 'gym_settings_cubit.dart';
import 'gym_settings_repository.dart';

const _defaults = {
  'welcome': 'Welcome to {{gym}}, {{name}}!\n\nMember code: {{code}}\n{{planLine}}\nManage your plan, dues and check-ins anytime:\n{{portalUrl}}\n\nSee you at the gym!',
  'pin': 'Hi {{name}},\n\nYour check-in PIN at {{gym}} is {{pin}}.\nUse it with your mobile number at the entrance tablet.\n\nOr sign in to your member portal:\n{{portalUrl}}',
  'paymentDue': 'Hi {{name}}, a balance of {{amount}} is pending at {{gym}}. Tap to pay instantly with any UPI app: {{link}}',
  'paymentCustom': 'Hi {{name}}! Here’s your payment link for {{amount}} at {{gym}}{{gstNote}}. Tap to pay instantly with any UPI app: {{link}}',
  'planExpired': 'Hi {{name}}, we miss you at {{gym}}! Your {{plan}} ended on {{end}}. Come back this week and we’ll help you get right back on track.',
  'planEndingToday': 'Hi {{name}}, your {{plan}} at {{gym}} ends today. Renew now so your check-in keeps working tomorrow — don’t lose your streak!',
  'planEndingSoon': 'Hi {{name}}, your {{plan}} at {{gym}} ends on {{end}} ({{days}} days left). Renew now to keep your streak going strong.',
};

const _sample = {
  'welcome': {'name': 'Priya', 'code': 'SF-0042', 'gym': 'Shiva Fitness', 'planLine': 'Plan: Gold Yearly till 12 Dec 2026\n', 'portalUrl': 'app.repwise.co.in/portal/login'},
  'pin': {'name': 'Priya', 'gym': 'Shiva Fitness', 'pin': '4821', 'portalUrl': 'app.repwise.co.in/portal/login'},
  'paymentDue': {'name': 'Priya', 'gym': 'Shiva Fitness', 'amount': '₹1,500', 'link': 'pay.repwise.co.in/p/ab12cd'},
  'paymentCustom': {'name': 'Priya', 'gym': 'Shiva Fitness', 'amount': '₹2,000', 'gstNote': ' (GST included)', 'link': 'pay.repwise.co.in/p/ab12cd'},
  'planExpired': {'name': 'Priya', 'gym': 'Shiva Fitness', 'plan': 'Gold Monthly', 'end': '12 Nov 2026'},
  'planEndingToday': {'name': 'Priya', 'gym': 'Shiva Fitness', 'plan': 'Gold Monthly'},
  'planEndingSoon': {'name': 'Priya', 'gym': 'Shiva Fitness', 'plan': 'Gold Monthly', 'end': '28 Nov 2026', 'days': '7'},
};

class _Field {
  final String key, title, hint;
  final List<String> vars;
  const _Field(this.key, this.title, this.hint, this.vars);
}

const _fields = [
  _Field('welcome', 'Welcome message', 'Sent by hand from a member’s profile — introduces their code, plan and member portal.', ['name', 'code', 'gym', 'planLine', 'portalUrl']),
  _Field('pin', 'Check-in PIN', 'Sent right after generating a fresh PIN — the old one stops working immediately.', ['name', 'gym', 'pin', 'portalUrl']),
  _Field('paymentDue', 'Payment reminder — exact dues', 'Used when the amount matches the member’s pending balance exactly.', ['name', 'gym', 'amount', 'link']),
  _Field('paymentCustom', 'Payment request — custom amount', 'Used whenever staff types in a different amount.', ['name', 'gym', 'amount', 'gstNote', 'link']),
  _Field('planExpired', 'Plan already expired', 'Shown once a member’s plan has ended.', ['name', 'gym', 'plan', 'end']),
  _Field('planEndingToday', 'Plan ends today', 'Shown on the last day of a plan.', ['name', 'gym', 'plan']),
  _Field('planEndingSoon', 'Plan ending soon', 'Shown while a few days are still left.', ['name', 'gym', 'plan', 'end', 'days']),
];

String _render(String tpl, Map<String, String> vars) => tpl.replaceAllMapped(RegExp(r'\{\{(\w+)\}\}'), (m) => vars[m.group(1)] ?? '');

/// Manual WhatsApp message templates (welcome/PIN/payment/plan-reminder) sent
/// by hand from a member's profile — mirrors web's settings/tabs/whatsapp.tsx.
/// Saved via the same PATCH /settings endpoint GymSettingsTab uses, just a
/// different field (manualWaTemplates).
class WhatsappTab extends StatelessWidget {
  const WhatsappTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => GymSettingsCubit(const GymSettingsRepository())..load(),
      child: const _WhatsappView(),
    );
  }
}

class _WhatsappView extends StatefulWidget {
  const _WhatsappView();
  @override
  State<_WhatsappView> createState() => _WhatsappViewState();
}

class _WhatsappViewState extends State<_WhatsappView> {
  final Map<String, TextEditingController> _ctrls = {for (final f in _fields) f.key: TextEditingController()};
  bool _initialized = false;

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _initFromGym(Map<String, dynamic> gym) {
    if (_initialized) return;
    _initialized = true;
    final tpl = (gym['manualWaTemplates'] as Map?)?.cast<String, dynamic>() ?? {};
    for (final f in _fields) {
      _ctrls[f.key]!.text = tpl[f.key]?.toString() ?? _defaults[f.key]!;
    }
  }

  Future<void> _save(BuildContext context) async {
    final cubit = context.read<GymSettingsCubit>();
    final ok = await cubit.save({
      'manualWaTemplates': {for (final f in _fields) f.key: _ctrls[f.key]!.text},
    });
    if (ok && context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved')));
  }

  void _insertToken(String key, String token) {
    final ctrl = _ctrls[key]!;
    final sel = ctrl.selection;
    final start = sel.start >= 0 ? sel.start : ctrl.text.length;
    final end = sel.end >= 0 ? sel.end : ctrl.text.length;
    final next = ctrl.text.replaceRange(start, end, '{{$token}}');
    final caret = start + token.length + 4;
    setState(() => ctrl.value = TextEditingValue(text: next, selection: TextSelection.collapsed(offset: caret)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<GymSettingsCubit, GymSettingsState>(
      builder: (context, state) {
        if (state.loading && state.gym == null) return const Center(child: CircularProgressIndicator());
        if (state.gym == null) return Center(child: Text(state.error ?? 'Could not load', style: TextStyle(color: c.danger)));
        _initFromGym(state.gym!);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.md)),
                child: Row(children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: c.okSoft, shape: BoxShape.circle),
                    child: Icon(Icons.chat_outlined, color: c.ok, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Manual WhatsApp alerts', style: TextStyle(fontWeight: FontWeight.w700)),
                        Text('Wording for the WhatsApp button on a member’s profile. Tap a token to insert it.', style: TextStyle(color: c.muted, fontSize: 12.5)),
                      ],
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 16),
              ..._fields.map((f) => _templateCard(c, f)),
              if (state.error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(state.error!, style: TextStyle(color: c.danger))),
              ElevatedButton(
                onPressed: state.saving ? null : () => _save(context),
                child: state.saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save changes'),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _templateCard(RepwiseColorSet c, _Field f) {
    final ctrl = _ctrls[f.key]!;
    final sample = (_sample[f.key] ?? {});
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(f.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(f.hint, style: TextStyle(color: c.muted, fontSize: 12.5)),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () => setState(() => ctrl.text = _defaults[f.key]!),
              icon: const Icon(Icons.restart_alt, size: 16),
              label: const Text('Reset'),
            ),
          ]),
          const SizedBox(height: 8),
          TextField(controller: ctrl, maxLines: 5, style: const TextStyle(fontSize: 13, fontFamily: 'monospace')),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: f.vars.map((v) => ActionChip(label: Text('{{$v}}', style: const TextStyle(fontSize: 11, fontFamily: 'monospace')), onPressed: () => _insertToken(f.key, v))).toList(),
          ),
          const SizedBox(height: 10),
          Text('PREVIEW', style: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.4)),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFFE5DDD5), borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 280),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(color: const Color(0xFFD9FDD3), borderRadius: BorderRadius.circular(10)),
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: ctrl,
                  builder: (context, value, _) {
                    final rendered = _render(value.text, sample.map((k, v) => MapEntry(k, v.toString())));
                    return Text(
                      rendered.isEmpty ? 'Nothing to send yet' : rendered,
                      style: TextStyle(fontSize: 13, color: const Color(0xFF111B21), fontStyle: rendered.isEmpty ? FontStyle.italic : FontStyle.normal),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
