import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/app_config.dart';
import '../../../core/share_links.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../billing/dues_repository.dart';
import '../settings/gym_settings_repository.dart';
import 'member_detail_cubit.dart';

/// One place to send a member a WhatsApp alert by hand — welcome message, a
/// fresh check-in PIN, a UPI payment request, or a plan-ending nudge — using
/// the gym's own editable wording (Settings → WhatsApp alerts). Mirrors
/// apps/web/src/components/alerts.tsx's SendAlertSheet, opened from the
/// member profile's WhatsApp quick action instead of a blank chat link.
Future<void> showSendAlertSheet(BuildContext context, {required Map<String, dynamic> member, required Map<String, dynamic>? currentMembership}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, scrollController) => _SendAlertSheet(member: member, currentMembership: currentMembership, scrollController: scrollController),
    ),
  );
}

class _SendAlertSheet extends StatefulWidget {
  final Map<String, dynamic> member;
  final Map<String, dynamic>? currentMembership;
  final ScrollController scrollController;
  const _SendAlertSheet({required this.member, required this.currentMembership, required this.scrollController});

  @override
  State<_SendAlertSheet> createState() => _SendAlertSheetState();
}

class _SendAlertSheetState extends State<_SendAlertSheet> {
  final _amountCtrl = TextEditingController();
  Map<String, dynamic>? _gym;
  bool _loadingGym = true;
  String? _payLinkToken;
  bool _loadingPayLink = false;

  @override
  void initState() {
    super.initState();
    final due = (widget.member['due'] as num?) ?? 0;
    if (due > 0) _amountCtrl.text = (due / 100).toString();
    _loadGym();
  }

  Future<void> _loadGym() async {
    try {
      final gym = await const GymSettingsRepository().fetchGym();
      if (mounted) setState(() { _gym = gym; _loadingGym = false; });
      _maybeFetchPayLink();
    } catch (_) {
      if (mounted) setState(() => _loadingGym = false);
    }
  }

  int get _paise => ((double.tryParse(_amountCtrl.text) ?? 0) * 100).round();

  Future<void> _maybeFetchPayLink() async {
    final upiId = _gym?['upiId']?.toString() ?? '';
    if (upiId.isEmpty || _paise <= 0) return;
    setState(() => _loadingPayLink = true);
    try {
      final due = ((widget.member['due'] as num?) ?? 0).toInt();
      final isDue = due > 0 && _paise == due;
      final gymName = _gym?['name']?.toString() ?? 'the gym';
      final note = isDue ? '$gymName dues' : '$gymName payment';
      final token = await const DuesRepository().createPayLink(widget.member['_id'].toString(), _paise, note);
      if (mounted) setState(() => _payLinkToken = token);
    } catch (_) {
      if (mounted) setState(() => _payLinkToken = null);
    } finally {
      if (mounted) setState(() => _loadingPayLink = false);
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  void _send(String phone, String body) {
    if (body.isEmpty) return;
    launchUrl(Uri.parse(waLink(phone, body)), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final m = widget.member;
    final current = widget.currentMembership;
    final phone = (m['phone'] ?? '').toString();
    final firstName = (m['name']?.toString() ?? '').split(' ').first;
    final gymName = _gym?['name']?.toString() ?? 'the gym';
    final t = (_gym?['manualWaTemplates'] as Map?)?.cast<String, dynamic>();
    final portalUrl = '${AppConfig.webAppUrl}/portal/login';

    final planLine = current?['planName'] != null ? 'Plan: ${current!['planName']} till ${formatDate(current['end'] as String?)}\n' : '';
    final welcomeMsg = renderTemplate(t?['welcome']?.toString(), {'name': firstName, 'code': (m['code'] ?? '').toString(), 'gym': gymName, 'planLine': planLine, 'portalUrl': portalUrl});

    final due = ((m['due'] as num?) ?? 0).toInt();
    final isDue = due > 0 && _paise == due;
    final upiId = _gym?['upiId']?.toString() ?? '';
    final payLink = _payLinkToken != null ? '${AppConfig.webAppUrl}/pay?t=$_payLinkToken' : '';
    final payMsg = upiId.isNotEmpty && _paise > 0 && payLink.isNotEmpty
        ? (isDue
            ? renderTemplate(t?['paymentDue']?.toString(), {'name': firstName, 'gym': gymName, 'amount': inr(_paise / 100), 'link': payLink})
            : renderTemplate(t?['paymentCustom']?.toString(), {'name': firstName, 'gym': gymName, 'amount': inr(_paise / 100), 'gstNote': _gym?['gstRegistered'] == true ? ' (GST included)' : '', 'link': payLink}))
        : '';

    final daysLeft = (current?['daysLeft'] as num?)?.toInt();
    String planMsg = '';
    if (current?['planName'] != null && daysLeft != null) {
      final planName = current!['planName'].toString();
      final end = formatDate(current['end'] as String?);
      if (daysLeft < 0) {
        planMsg = renderTemplate(t?['planExpired']?.toString(), {'name': firstName, 'gym': gymName, 'plan': planName, 'end': end});
      } else if (daysLeft == 0) {
        planMsg = renderTemplate(t?['planEndingToday']?.toString(), {'name': firstName, 'gym': gymName, 'plan': planName});
      } else {
        planMsg = renderTemplate(t?['planEndingSoon']?.toString(), {'name': firstName, 'gym': gymName, 'plan': planName, 'end': end, 'days': '$daysLeft'});
      }
    }

    return BlocBuilder<MemberDetailCubit, MemberDetailState>(
      builder: (context, state) {
        final pin = state.newPin;
        final pinMsg = pin != null ? renderTemplate(t?['pin']?.toString(), {'name': firstName, 'gym': gymName, 'pin': pin, 'portalUrl': portalUrl}) : '';
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: _loadingGym
              ? const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()))
              : ListView(
                  controller: widget.scrollController,
                  children: [
                    Center(child: Container(width: 36, height: 4, margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: c.lineStrong, borderRadius: BorderRadius.circular(2)))),
                    Text('Send alert', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    Text(m['name']?.toString() ?? '', style: TextStyle(color: c.muted)),
                    const SizedBox(height: 16),
                    _row(c, icon: Icons.badge_outlined, title: 'Welcome / joining message', sub: 'Member code and current plan.', child: _sendButton(c, phone, welcomeMsg)),
                    _row(
                      c,
                      icon: Icons.key_outlined,
                      title: 'Generate & send PIN',
                      sub: 'Creates a new check-in PIN — the old one stops working right away.',
                      child: pin != null
                          ? Row(mainAxisSize: MainAxisSize.min, children: [
                              Text(pin, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 2)),
                              const SizedBox(width: 12),
                              _sendButton(c, phone, pinMsg),
                            ])
                          : ElevatedButton(onPressed: () => context.read<MemberDetailCubit>().resetPin(), child: const Text('Generate PIN')),
                    ),
                    _row(
                      c,
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'Payment alert',
                      sub: due > 0 ? '${inr(due / 100)} due' : 'A UPI pay link for any amount.',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            SizedBox(
                              width: 110,
                              child: TextField(
                                controller: _amountCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(prefixText: '₹', isDense: true),
                                onChanged: (_) {
                                  setState(() {});
                                  _maybeFetchPayLink();
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            _loadingPayLink
                                ? const Padding(padding: EdgeInsets.all(8), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                                : _sendButton(c, phone, payMsg),
                          ]),
                          if (upiId.isEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Add your UPI ID in Settings to send a pay link.', style: TextStyle(color: c.muted, fontSize: 12))),
                        ],
                      ),
                    ),
                    if (planMsg.isNotEmpty)
                      _row(
                        c,
                        icon: Icons.hourglass_bottom_outlined,
                        title: 'Plan ending soon',
                        sub: current?['planName'] != null ? '${current!['planName']} · ${formatDate(current['end'] as String?)}' : null,
                        child: _sendButton(c, phone, planMsg),
                      ),
                  ],
                ),
        );
      },
    );
  }

  Widget _row(RepwiseColorSet c, {required IconData icon, required String title, String? sub, required Widget child}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: c.line), borderRadius: BorderRadius.circular(RepwiseRadius.md)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 2),
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: c.surface2, shape: BoxShape.circle),
            child: Icon(icon, size: 16, color: c.ink2),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                if (sub != null) Text(sub, style: TextStyle(color: c.muted, fontSize: 12.5)),
                const SizedBox(height: 8),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sendButton(RepwiseColorSet c, String phone, String body) {
    final enabled = body.isNotEmpty;
    return ElevatedButton.icon(
      onPressed: enabled ? () => _send(phone, body) : null,
      style: ElevatedButton.styleFrom(backgroundColor: c.ok, minimumSize: const Size(0, 36)),
      icon: const Icon(Icons.chat_outlined, size: 15),
      label: const Text('Send', style: TextStyle(fontSize: 13)),
    );
  }
}
