import 'package:flutter/material.dart';
import '../../../auth_store.dart';
import '../../../core/api_error.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import '../../login_screen.dart';
import '../automations/automations_screen.dart';
import '../care_plans/care_plans_screen.dart';
import '../classes/classes_screen.dart';
import '../checkin/kiosk_screen.dart';
import '../equipment/equipment_screen.dart';
import '../expenses/expenses_screen.dart';
import '../inventory/inventory_screen.dart';
import '../leads/leads_screen.dart';
import '../macro_plans/macro_plans_screen.dart';
import '../payroll/my_payroll_screen.dart';
import '../payroll/payroll_admin_screen.dart';
import '../plans/plans_screen.dart';
import '../reports/reports_screen.dart';
import '../wallet/wallet_screen.dart';
import '../settings/appearance_tab.dart';
import '../settings/audit_tab.dart';
import '../settings/billing_tab.dart';
import '../settings/branches_tab.dart';
import '../settings/desk_rules_tab.dart';
import '../settings/gym_settings_tab.dart';
import '../settings/import_tab.dart';
import '../settings/security_tab.dart';
import '../settings/staff_tab.dart';
import '../settings/whatsapp_tab.dart';
import '../staff_session.dart';

class _Link {
  final String perm;
  final String label;
  final String? subtitle;
  final IconData icon;
  final Widget Function() build;
  // True for screens that already supply their own Scaffold+AppBar (e.g.
  // ReportsScreen, for its export action) — wrapping those in another
  // Scaffold+AppBar here would double the header.
  final bool ownChrome;
  _Link({required this.perm, required this.label, this.subtitle, required this.icon, required this.build, this.ownChrome = false});
}

/// Full "More" page — mirrors the mockup exactly: dark profile hero, a
/// quick-link grid, then a flat "SETTINGS" row list, then sign-out. Replaces
/// both the old bottom-sheet "More" and the tab-based SettingsScreen.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  List<_Link> _grid() => [
        _Link(perm: 'classes.read', label: 'Classes', icon: Icons.event_outlined, build: () => const ClassesScreen(), ownChrome: true),
        _Link(perm: 'leads.write', label: 'Leads', icon: Icons.contact_phone_outlined, build: () => const LeadsScreen()),
        _Link(perm: 'members.read', label: 'Plans', icon: Icons.layers_outlined, build: () => const PlansScreen()),
        _Link(perm: 'expenses.read', label: 'Expenses', icon: Icons.account_balance_wallet_outlined, build: () => const ExpensesScreen()),
        _Link(perm: 'equipment.read', label: 'Equipment', icon: Icons.fitness_center_outlined, build: () => const EquipmentScreen()),
        _Link(perm: 'inventory.read', label: 'Inventory', icon: Icons.inventory_2_outlined, build: () => const InventoryScreen(), ownChrome: true),
        _Link(perm: 'reports.read', label: 'Reports', icon: Icons.bar_chart_outlined, build: () => const ReportsScreen(), ownChrome: true),
        _Link(perm: 'automations.manage', label: 'Automations', icon: Icons.bolt_outlined, build: () => const AutomationsScreen()),
        _Link(perm: 'carePlans.read', label: 'Diet plans', icon: Icons.restaurant_outlined, build: () => const CarePlansScreen(kind: 'diet', title: 'Diet plans'), ownChrome: true),
        _Link(perm: 'carePlans.read', label: 'Workout plans', icon: Icons.sports_gymnastics_outlined, build: () => const CarePlansScreen(kind: 'workout', title: 'Workout plans'), ownChrome: true),
        _Link(perm: 'dietplans.read', label: 'Macro plans', icon: Icons.local_dining_outlined, build: () => const MacroPlansScreen(), ownChrome: true),
        _Link(perm: 'payroll.read', label: 'Payroll', icon: Icons.payments_outlined, build: () => const PayrollAdminScreen(), ownChrome: true),
        _Link(perm: 'checkin.do', label: 'Kiosk', icon: Icons.tablet_mac_outlined, build: () => const KioskScreen()),
        _Link(perm: '', label: 'My payday', icon: Icons.access_time_outlined, build: () => const MyPayrollScreen(), ownChrome: true),
        _Link(perm: 'wallet.read', label: 'Wallet', icon: Icons.account_balance_wallet_outlined, build: () => const WalletScreen(), ownChrome: true),
      ];

  List<_Link> _settingsRows() => [
        _Link(perm: 'settings.write', label: 'Gym & GST', subtitle: 'Name, address, tax details', icon: Icons.storefront_outlined, build: () => const GymSettingsTab()),
        _Link(perm: 'settings.write', label: 'WhatsApp templates', subtitle: 'Welcome, PIN, payment and plan-reminder wording', icon: Icons.chat_outlined, build: () => const WhatsappTab()),
        _Link(perm: '', label: 'Branches', subtitle: 'Locations this gym runs at', icon: Icons.store_mall_directory_outlined, build: () => const BranchesTab()),
        _Link(perm: '', label: 'Billing', subtitle: 'Subscription, payment history', icon: Icons.receipt_long_outlined, build: () => const BillingTab()),
        _Link(perm: 'settings.write', label: 'Front desk rules', subtitle: 'Check-in, dues, kiosk PIN', icon: Icons.door_front_door_outlined, build: () => const DeskRulesTab()),
        _Link(perm: 'staff.manage', label: 'Staff & roles', subtitle: 'Who can sign in and what they can do', icon: Icons.badge_outlined, build: () => const StaffTab()),
        _Link(perm: 'audit.read', label: 'Audit log', subtitle: 'Every change, who and when', icon: Icons.history, build: () => const AuditTab()),
        _Link(perm: 'members.write', label: 'Import members', subtitle: 'Bring your register across from a CSV', icon: Icons.upload_file_outlined, build: () => const ImportTab()),
        _Link(perm: '', label: 'Security', subtitle: 'Password, two-step sign-in', icon: Icons.lock_outline, build: () => const SecurityTab()),
        _Link(perm: '', label: 'Appearance', subtitle: 'Light, dark or system theme', icon: Icons.palette_outlined, build: () => const AppearanceTab()),
      ];

  Future<void> _signOutEverywhere(BuildContext context) async {
    try {
      await StaffApiClient.instance.post('/auth/logout-all');
    } on ApiError catch (_) {}
    await AuthStore.instance.clearStaffToken();
    StaffSession.instance.clear();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final session = StaffSession.instance;
    final grid = _grid().where((l) => l.perm.isEmpty || session.can(l.perm)).toList();
    final settingsRows = _settingsRows().where((l) => l.perm.isEmpty || session.can(l.perm)).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GradientHeroCard(
            child: Row(
              children: [
                CircleAvatar(radius: 26, backgroundColor: Colors.white.withValues(alpha: 0.15), child: Text(_initials(session.user?.name ?? ''), style: const TextStyle(color: RepwiseColors.lime, fontWeight: FontWeight.w800, fontSize: 18))),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(session.user?.name ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                      Text('${_cap(session.user?.role ?? '')} · ${session.gym?.name ?? ''}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    ],
                  ),
                ),
                if (session.branches.length > 1)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: RepwiseColors.lime, borderRadius: BorderRadius.circular(999)),
                    child: Text('${session.branches.length} branches', style: const TextStyle(color: RepwiseColors.plum, fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.85,
            children: grid.map((l) => _gridTile(context, l)).toList(),
          ),
          const SizedBox(height: 20),
          Text('SETTINGS', style: TextStyle(color: c.muted, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
            child: Column(
              children: settingsRows.asMap().entries.map((e) {
                final last = e.key == settingsRows.length - 1;
                return Column(
                  children: [
                    ListTile(
                      leading: Icon(e.value.icon, color: c.accent),
                      title: Text(e.value.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: e.value.subtitle != null ? Text(e.value.subtitle!) : null,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: Text(e.value.label)), body: e.value.build()))),
                    ),
                    if (!last) Divider(height: 1, color: c.line, indent: 16, endIndent: 16),
                  ],
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: () => _signOutEverywhere(context),
            style: OutlinedButton.styleFrom(foregroundColor: c.danger, side: BorderSide(color: c.danger.withValues(alpha: 0.4)), minimumSize: const Size.fromHeight(48)),
            child: const Text('Sign out everywhere'),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _gridTile(BuildContext context, _Link l) {
    final c = context.colors;
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(RepwiseRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(RepwiseRadius.md),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => l.ownChrome ? l.build() : Scaffold(appBar: AppBar(title: Text(l.label)), body: l.build()))),
        child: Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(l.icon, color: c.accent, size: 22),
              const SizedBox(height: 8),
              Text(l.label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).take(2);
    return parts.map((s) => s[0].toUpperCase()).join();
  }

  String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
