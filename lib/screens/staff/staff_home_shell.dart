import 'package:flutter/material.dart';
import '../../auth_store.dart';
import '../../theme.dart';
import '../login_screen.dart';
import 'more/more_screen.dart';
import 'staff_billing_screen.dart';
import 'staff_checkin_screen.dart';
import 'staff_dashboard_screen.dart';
import 'staff_members_screen.dart';
import 'staff_session.dart';

class _Tab {
  final String perm;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget Function() build;
  _Tab({required this.perm, required this.label, required this.icon, required this.selectedIcon, required this.build});
}

/// Staff/admin shell: tabs are filtered by the signed-in user's `perms` (from
/// GET /auth/me) — mirrors the web's `can(perm)`. Bottom bar (phone/tablet) and
/// side rail (desktop, >=1024px — matches the web's own `lg:hidden` breakpoint)
/// both use the mockup pack's dark-gradient + lime-active styling; "More" is a
/// full page (see more/more_screen.dart), not an overflow sheet.
class StaffHomeShell extends StatefulWidget {
  const StaffHomeShell({super.key});
  @override
  State<StaffHomeShell> createState() => _StaffHomeShellState();
}

class _StaffHomeShellState extends State<StaffHomeShell> {
  int _index = 0;

  late final List<_Tab> _candidates = [
    _Tab(perm: 'members.read', label: 'Today', icon: Icons.dashboard_outlined, selectedIcon: Icons.dashboard, build: () => const StaffDashboardScreen()),
    _Tab(perm: 'checkin.do', label: 'Check-in', icon: Icons.qr_code_scanner_outlined, selectedIcon: Icons.qr_code_scanner, build: () => const StaffCheckinScreen()),
    _Tab(perm: 'members.read', label: 'Members', icon: Icons.people_outline, selectedIcon: Icons.people, build: () => const StaffMembersScreen()),
    _Tab(perm: 'billing.collect', label: 'Payments', icon: Icons.currency_rupee, selectedIcon: Icons.currency_rupee, build: () => const StaffBillingScreen()),
  ];

  List<_Tab> get _tabs => _candidates.where((t) => StaffSession.instance.can(t.perm)).toList();

  /// Tablet/desktop rail selection — tabs + a trailing "More" entry, all shown
  /// directly (no overflow) since the rail has room per the mockup.
  int _railIndex = 0;

  Future<void> _signOut() async {
    await AuthStore.instance.clearStaffToken();
    StaffSession.instance.clear();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    if (tabs.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Repwise staff')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Your account does not have access to any of the staff screens in this app yet.', textAlign: TextAlign.center),
                const SizedBox(height: 16),
                TextButton(onPressed: _signOut, child: const Text('Sign out')),
              ],
            ),
          ),
        ),
      );
    }
    // Valid range is 0..tabs.length inclusive — tabs.length itself is "More".
    final index = _index.clamp(0, tabs.length);

    return LayoutBuilder(
      builder: (context, constraints) {
        // Matches the web app's own breakpoint exactly (shell.tsx: `lg:hidden` on
        // the bottom nav, Tailwind's lg = 1024px) — phones AND tablets get the
        // bottom bar; only wider screens get the side rail.
        final isWide = constraints.maxWidth >= 1024;
        if (isWide) return _buildWide(context, tabs);

        return Scaffold(
          appBar: _appBar(context),
          body: IndexedStack(index: index, children: [...tabs.map((t) => t.build()), const MoreScreen()]),
          bottomNavigationBar: _MobileNavBar(
            labels: [...tabs.map((t) => t.label), 'More'],
            icons: [...tabs.map((t) => t.icon), Icons.menu],
            activeIcons: [...tabs.map((t) => t.selectedIcon), Icons.menu],
            selected: index < tabs.length ? index : tabs.length,
            onSelected: (i) => setState(() => _index = i),
            moreIndex: tabs.length,
          ),
        );
      },
    );
  }

  AppBar _appBar(BuildContext context) => AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const RepwiseLogo(size: 30),
            const SizedBox(width: 10),
            Flexible(child: Text(StaffSession.instance.gym?.name ?? 'Repwise staff', overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          if (StaffSession.instance.branches.length > 1) _branchPicker(),
        ],
      );

  /// Desktop layout: a persistent dark-gradient rail with every section
  /// stacked icon-above-label, Kiosk + avatar pinned at the bottom (mockup's
  /// "Shared — tablet side rail"). A trailing "More" entry opens the same
  /// MoreScreen that phones get via the bottom bar.
  Widget _buildWide(BuildContext context, List<_Tab> tabs) {
    final items = [...tabs.map((t) => (t.icon, t.label, t.build)), (Icons.menu, 'More', () => const MoreScreen())];
    final railIndex = _railIndex.clamp(0, items.length - 1);
    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 220,
            decoration: const BoxDecoration(gradient: RepwiseGradients.nav),
            child: SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 16),
                  const RepwiseLogo(size: 44),
                  const SizedBox(height: 16),
                  Expanded(
                    child: ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (context, i) {
                        final active = i == railIndex;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          child: Material(
                            color: active ? Colors.white.withValues(alpha: 0.12) : Colors.transparent,
                            borderRadius: BorderRadius.circular(RepwiseRadius.md),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(RepwiseRadius.md),
                              onTap: () => setState(() => _railIndex = i),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: Column(
                                  children: [
                                    Icon(items[i].$1, color: active ? RepwiseColors.lime : Colors.white70, size: 22),
                                    const SizedBox(height: 6),
                                    Text(items[i].$2, style: TextStyle(color: active ? RepwiseColors.lime : Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.logout, color: Colors.white70), onPressed: _signOut, tooltip: 'Sign out'),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                _appBar(context),
                Expanded(child: KeyedSubtree(key: ValueKey(railIndex), child: items[railIndex].$3())),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _branchPicker() {
    final session = StaffSession.instance;
    return ValueListenableBuilder<String?>(
      valueListenable: session.selectedBranchId,
      builder: (context, selected, _) {
        final current = session.branches.where((b) => b.branchId == selected).map((b) => b.name).firstOrNull ?? 'All branches';
        return TextButton(
          onPressed: () => _pickBranch(context),
          child: Text(current, style: const TextStyle(color: Colors.white)),
        );
      },
    );
  }

  Future<void> _pickBranch(BuildContext context) async {
    final session = StaffSession.instance;
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('All branches'),
              onTap: () {
                session.selectedBranchId.value = null;
                Navigator.pop(context);
              },
            ),
            ...session.branches.map(
              (b) => ListTile(
                title: Text(b.name),
                onTap: () {
                  session.selectedBranchId.value = b.branchId;
                  Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dark-gradient bottom bar matching the mockup's "Shared — mobile tab bar"
/// exactly: lime pill-behind-icon + lime label when active, muted lavender
/// when inactive, dark plum-to-black gradient background.
class _MobileNavBar extends StatelessWidget {
  final List<String> labels;
  final List<IconData> icons;
  final List<IconData> activeIcons;
  final int selected;
  final int moreIndex;
  final ValueChanged<int> onSelected;
  const _MobileNavBar({required this.labels, required this.icons, required this.activeIcons, required this.selected, required this.moreIndex, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: RepwiseGradients.nav),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: List.generate(labels.length, (i) {
              final active = i == selected;
              return Expanded(
                child: InkWell(
                  onTap: () => onSelected(i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 48,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: active ? Colors.white.withValues(alpha: 0.12) : Colors.transparent, borderRadius: BorderRadius.circular(999)),
                        child: Icon(active ? activeIcons[i] : icons[i], size: 20, color: active ? RepwiseColors.lime : Colors.white60),
                      ),
                      const SizedBox(height: 4),
                      Text(labels[i], style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: active ? RepwiseColors.lime : Colors.white60)),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
