import 'package:flutter/material.dart';

import '../format.dart';
import '../theme.dart';

/// Mirrors apps/web/src/components/ui.tsx's Panel/PanelHeader — a bordered card with a muted header row.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry margin;
  const Panel({super.key, required this.child, this.margin = const EdgeInsets.only(top: 16)});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(RepwiseRadius.md),
        border: Border.all(color: c.line),
        boxShadow: RepwiseShadows.card(Theme.of(context).brightness),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class PanelHeader extends StatelessWidget {
  final String title;
  final Widget? action;
  const PanelHeader({super.key, required this.title, this.action});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.ink),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// Mirrors the mockup pack's status pills: active/paid=ok (green), expiring=warn
/// (amber, "Ends tmrw"), expired/blocked/out=muted (grey), due/no=danger (red/pink),
/// frozen/upcoming=accent (purple). Pure rounded pill, bold text — no leading dot
/// (the earlier dot+label style doesn't appear anywhere in the reference mockups).
enum BadgeTone { active, expiring, frozen, expired, due, none }

class StatusBadge extends StatelessWidget {
  final String label;
  final BadgeTone tone;
  const StatusBadge({super.key, required this.label, this.tone = BadgeTone.none});

  factory StatusBadge.fromStatus(String status) {
    final tone = switch (status) {
      'active' || 'allowed' || 'paid' || 'in' => BadgeTone.active,
      'expiring' => BadgeTone.expiring,
      'frozen' || 'upcoming' => BadgeTone.frozen,
      'expired' || 'cancelled' || 'out' || 'void' => BadgeTone.expired,
      'due' || 'unpaid' || 'no' || 'failed' || 'blocked' => BadgeTone.due,
      _ => BadgeTone.none,
    };
    return StatusBadge(label: status, tone: tone);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (bg, fg) = switch (tone) {
      BadgeTone.active => (c.okSoft, c.ok),
      BadgeTone.expiring => (c.warnSoft, c.warn),
      BadgeTone.frozen => (c.accentSoft, c.accent),
      BadgeTone.expired => (c.surface2, c.muted),
      BadgeTone.due => (c.dangerSoft, c.danger),
      BadgeTone.none => (c.surface2, c.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// A screen scaffold shared by every signed-in portal page: scrollable body with
/// consistent side padding, matching the web app's PortalShell container width/feel.
class PortalScaffold extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  final Future<void> Function()? onRefresh;

  const PortalScaffold({super.key, required this.title, this.subtitle, required this.child, this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final body = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      physics: const AlwaysScrollableScrollPhysics(),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.ink),
            ),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(subtitle!, style: TextStyle(fontSize: 14, color: c.muted)),
              ),
            child,
          ],
        ),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: onRefresh != null ? RefreshIndicator(onRefresh: onRefresh!, child: body) : body,
      ),
    );
  }
}

class CenteredSpinner extends StatelessWidget {
  const CenteredSpinner({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 40),
    child: Center(child: CircularProgressIndicator()),
  );
}

class EmptyRow extends StatelessWidget {
  final String text;
  const EmptyRow(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Center(
      child: Text(text, style: TextStyle(color: context.colors.muted, fontSize: 14)),
    ),
  );
}

class ErrorBanner extends StatelessWidget {
  final String message;
  const ErrorBanner(this.message, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: c.dangerSoft, borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
      child: Text(message, style: TextStyle(color: c.danger, fontSize: 13)),
    );
  }
}

/// Mirrors the web's MetricTile: icon chip + eyebrow label + big tabular number
/// + optional footer/trend pill. The icon chip is what the plain version lacked —
/// it's the single biggest "looks designed, not default" cue on a dashboard.
class MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final bool danger;
  final String? footer;
  final IconData? icon;
  final Color? tint;
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    this.danger = false,
    this.footer,
    this.icon,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final chipColor = danger ? c.danger : (tint ?? c.accent);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(RepwiseRadius.md),
        border: Border.all(color: c.line),
        boxShadow: RepwiseShadows.card(Theme.of(context).brightness),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: chipColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(RepwiseRadius.sm),
                  ),
                  child: Icon(icon, size: 15, color: chipColor),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: danger ? c.danger : c.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                footer!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: c.muted, fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }
}

/// A rounded dark-gradient card for "hero" surfaces (,
/// Member profile's current-plan, Payments' money-in) — stays dark in both
/// light and dark app mode, per the mockup pack.
class GradientHeroCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const GradientHeroCard({super.key, required this.child, this.padding = const EdgeInsets.all(20)});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(gradient: RepwiseGradients.hero, borderRadius: BorderRadius.circular(RepwiseRadius.lg)),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: child,
      ),
    );
  }
}

/// Fully-rounded segmented tab track (Payments' Ledger/Dues/Day close/GST,
/// Member profile's Overview/Payments/Visits/Details) — a grey pill track with
/// a white pill behind the selected label, replacing the underlined TabBar.
class PillTabs extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  const PillTabs({super.key, required this.labels, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(999)),
      child: Row(
        children: List.generate(labels.length, (i) {
          final active = i == selected;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: active ? c.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: active ? RepwiseShadows.card(Theme.of(context).brightness) : null,
                ),
                child: Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: active ? c.ink : c.muted),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Circular "days left" progress ring (Check-in's member card) — fraction is
/// days-left / plan length when known, else just shows the number with a full ring.
class DaysLeftRing extends StatelessWidget {
  final int? daysLeft;
  final double fraction;
  final double size;
  const DaysLeftRing({super.key, required this.daysLeft, this.fraction = 1, this.size = 64});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _RingPainter(fraction: fraction.clamp(0, 1), color: c.accent, track: c.surface2),
          ),
          Text(
            daysLeft != null ? '${daysLeft}d' : '—',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: size * 0.22, color: c.ink),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fraction;
  final Color color;
  final Color track;
  _RingPainter({required this.fraction, required this.color, required this.track});

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.1;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 6.2832, false, trackPaint);
    canvas.drawArc(rect, -1.5708, 6.2832 * fraction, false, fgPaint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.fraction != fraction || oldDelegate.color != color;
}

class QuickAction {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  QuickAction({required this.label, required this.icon, required this.onTap});
}

/// Row of equal white rounded-square tiles with icon+label (Check-in's
/// Admission/Collect dues/Renew/Kiosk; Member profile's Call/WhatsApp/Renew/Freeze).
class QuickActionRow extends StatelessWidget {
  final List<QuickAction> actions;
  const QuickActionRow({super.key, required this.actions});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: actions
          .map(
            (a) => Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Material(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(RepwiseRadius.md),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(RepwiseRadius.md),
                    onTap: a.onTap,
                    child: Container(
                      height: 76,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(RepwiseRadius.md),
                        border: Border.all(color: c.line),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(a.icon, size: 20, color: c.accent),
                          const SizedBox(height: 6),
                          Text(
                            a.label,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.ink),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

/// A small circular avatar with initials, tinted by the accent palette — used
/// wherever a list shows a person (member/lead/staff) without a real photo.
class InitialsAvatar extends StatelessWidget {
  final String name;
  final double size;
  const InitialsAvatar({super.key, required this.name, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s[0].toUpperCase())
        .join();
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: c.accentSoft,
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: TextStyle(color: c.accent, fontWeight: FontWeight.w700, fontSize: size * 0.36),
      ),
    );
  }
}

String _iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// A tappable chip that opens a preset + custom date-range picker — mirrors
/// the "Today/This week/This month/Custom/All" range filters the web app has
/// on door log, ledger, leads and audit screens (Flutter previously had none).
/// `onChanged` gets ISO `from`/`to` strings (both null means "All time").
class DateRangeButton extends StatelessWidget {
  final String? from;
  final String? to;
  final bool allowAll;
  final ValueChanged<({String? from, String? to})> onChanged;
  const DateRangeButton({super.key, required this.from, required this.to, required this.onChanged, this.allowAll = true});

  String get _label {
    if (from == null && to == null) return allowAll ? 'All time' : 'Pick dates';
    final now = DateTime.now();
    final today = _iso(now);
    if (from == today && to == today) return 'Today';
    final weekStart = _iso(now.subtract(Duration(days: now.weekday - 1)));
    if (from == weekStart && to == today) return 'This week';
    final monthStart = _iso(DateTime(now.year, now.month, 1));
    if (from == monthStart && to == today) return 'This month';
    if (from != null && to != null) return '${formatDate(from)} – ${formatDate(to)}';
    return 'Custom';
  }

  Future<void> _open(BuildContext context) async {
    final now = DateTime.now();
    final today = _iso(now);
    final picked = await showModalBottomSheet<({String? from, String? to})>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: const Text('Today'), onTap: () => Navigator.pop(ctx, (from: today, to: today))),
            ListTile(title: const Text('This week'), onTap: () => Navigator.pop(ctx, (from: _iso(now.subtract(Duration(days: now.weekday - 1))), to: today))),
            ListTile(title: const Text('This month'), onTap: () => Navigator.pop(ctx, (from: _iso(DateTime(now.year, now.month, 1)), to: today))),
            ListTile(
              title: const Text('Custom range'),
              onTap: () async {
                Navigator.pop(ctx);
                final range = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(now.year + 1),
                  initialDateRange: from != null && to != null ? DateTimeRange(start: DateTime.parse(from!), end: DateTime.parse(to!)) : null,
                );
                if (range != null) onChanged((from: _iso(range.start), to: _iso(range.end)));
              },
            ),
            if (allowAll) ListTile(title: const Text('All time'), onTap: () => Navigator.pop(ctx, (from: null, to: null))),
          ],
        ),
      ),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(onPressed: () => _open(context), icon: const Icon(Icons.date_range_outlined, size: 18), label: Text(_label));
  }
}
