import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../core/api_error.dart';
import '../../../format.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import '../plans/plans_screen.dart' show planColorSwatches;
import 'export_screen.dart';

const _methodColors = {'upi': Color(0xFF6B3FA0), 'cash': RepwiseColors.lime, 'card': Color(0xFF17101F), 'bank': Color(0xFF2453FF)};
const _weekdayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

const _rangeOptions = {'7 days': 7, 'This month': 30, 'Last month': 60};

/// Analytics dashboard (GET /insights/reports) — mirrors the mockup: PillTabs
/// date range, a dark Revenue hero + 3 KPI cards, Collections-by-day and Busy-
/// hours bar charts, a Payment-methods breakdown, plus plan-mix/lead-funnel
/// extras. A link to the downloadable reports picker sits in the app bar.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;
  int _rangeTab = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final days = _rangeOptions.values.elementAt(_rangeTab);
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/insights/reports', query: {'days': days});
      if (mounted) setState(() => _data = r);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [IconButton(icon: const Icon(Icons.file_download_outlined), tooltip: 'Export', onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExportScreen())))],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: TextStyle(color: c.danger)))
              : _body(context, _data!),
    );
  }

  Widget _body(BuildContext context, Map<String, dynamic> d) {
    final c = context.colors;
    final revenue = (d['revenue'] as List?) ?? [];
    final planMix = (d['planMix'] as List?) ?? [];
    final funnel = (d['funnel'] as Map?)?.cast<String, dynamic>() ?? {};
    final byMethod = (d['byMethod'] as Map?)?.cast<String, dynamic>() ?? {};
    final bySource = (d['bySource'] as Map?)?.cast<String, dynamic>() ?? {};
    final renewal = (d['renewal'] as Map?)?.cast<String, dynamic>() ?? {};
    final heat = (d['heat'] as List?) ?? [];
    final maxRevenue = revenue.fold<double>(1, (m, r) => ((r as Map)['amount'] as num) > m ? (r['amount'] as num).toDouble() : m);
    final maxHeat = heat.fold<num>(1, (m, day) => (day as List).fold<num>(m, (m2, v) => (v as num) > m2 ? v : m2));
    final totalMethod = byMethod.values.fold<num>(0, (s, v) => s + (v as num));
    final maxSource = bySource.values.fold<num>(1, (m, v) => (v as num) > m ? v : m);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PillTabs(labels: _rangeOptions.keys.toList(), selected: _rangeTab, onChanged: (i) {
            setState(() => _rangeTab = i);
            _load();
          }),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: GradientHeroCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Revenue', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12)),
                    const SizedBox(height: 6),
                    Text(inr(((d['totalRevenue'] ?? 0) as num) / 100), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: MetricTile(label: 'Net profit', value: inr(((d['netProfit'] ?? 0) as num) / 100), icon: Icons.savings_outlined, tint: c.ok, footer: 'after ${inr(((d['totalExpenses'] ?? 0) as num) / 100)} expenses')),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: MetricTile(label: 'New members', value: '${d['newMembers'] ?? 0}', icon: Icons.person_add_alt_outlined)),
            const SizedBox(width: 10),
            Expanded(child: MetricTile(label: 'Renewal rate', value: renewal['rate'] != null ? '${(((renewal['rate'] as num) * 100)).round()}%' : '—', icon: Icons.autorenew, tint: c.ok)),
          ]),
          const SizedBox(height: 20),
          _chartCard(
            context,
            'Collections by day',
            SizedBox(
              height: 140,
              child: BarChart(BarChartData(
                alignment: BarChartAlignment.spaceAround,
                gridData: const FlGridData(show: false),
                titlesData: const FlTitlesData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: revenue.asMap().entries.map((e) {
                  final amount = ((e.value as Map)['amount'] as num).toDouble();
                  final isLast2 = e.key >= revenue.length - 2;
                  return BarChartGroupData(x: e.key, barRods: [BarChartRodData(toY: amount / maxRevenue * 100, color: isLast2 ? c.accent : c.accentSoft, width: 6, borderRadius: BorderRadius.circular(3))]);
                }).toList(),
              )),
            ),
          ),
          const SizedBox(height: 16),
          _chartCard(
            context,
            'Busy hours',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Check-ins by weekday and hour · darker = busier', style: TextStyle(color: c.muted, fontSize: 11.5)),
                const SizedBox(height: 10),
                ...List.generate(heat.length, (d) {
                  final row = (heat[d] as List);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 1.5),
                    child: Row(children: [
                      SizedBox(width: 30, child: Text(_weekdayLabels[d], style: TextStyle(color: c.muted, fontSize: 10.5, fontWeight: FontWeight.w700))),
                      Expanded(
                        child: Row(
                          children: List.generate(row.length, (h) {
                            final v = (row[h] as num);
                            final frac = (v / maxHeat).clamp(0.0, 1.0);
                            return Expanded(
                              child: Container(
                                margin: const EdgeInsets.all(1),
                                height: 11,
                                decoration: BoxDecoration(color: Color.lerp(c.accentSoft, c.accent, frac), borderRadius: BorderRadius.circular(2)),
                              ),
                            );
                          }),
                        ),
                      ),
                    ]),
                  );
                }),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(left: 30),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text('5 AM', style: TextStyle(color: c.muted, fontSize: 10.5)),
                    Text('9 AM', style: TextStyle(color: c.muted, fontSize: 10.5)),
                    Text('1 PM', style: TextStyle(color: c.muted, fontSize: 10.5)),
                    Text('5 PM', style: TextStyle(color: c.muted, fontSize: 10.5)),
                    Text('9 PM', style: TextStyle(color: c.muted, fontSize: 10.5)),
                  ]),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _chartCard(
            context,
            'Payment methods',
            Row(
              children: [
                SizedBox(
                  width: 110,
                  height: 110,
                  child: totalMethod <= 0
                      ? null
                      : PieChart(PieChartData(
                          sectionsSpace: 2,
                          centerSpaceRadius: 32,
                          sections: byMethod.entries.where((e) => (e.value as num) > 0).map((e) {
                            return PieChartSectionData(value: (e.value as num).toDouble(), color: _methodColors[e.key] ?? c.accent, radius: 20, showTitle: false);
                          }).toList(),
                        )),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: byMethod.entries.map((e) {
                      final pct = totalMethod > 0 ? ((e.value as num) / totalMethod * 100).round() : 0;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(children: [
                          Container(width: 10, height: 10, decoration: BoxDecoration(color: _methodColors[e.key] ?? c.accent, shape: BoxShape.circle)),
                          const SizedBox(width: 8),
                          Expanded(child: Text(e.key.toString().toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
                          Text('$pct%', style: const TextStyle(fontWeight: FontWeight.w800)),
                        ]),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          if (planMix.isNotEmpty) ...[
            const SizedBox(height: 16),
            _chartCard(
              context,
              'Active members by plan',
              Column(
                children: planMix.map((p) {
                  final m = (p as Map).cast<String, dynamic>();
                  final maxPlan = planMix.map((x) => (x as Map)['count'] as num).reduce((a, b) => a > b ? a : b);
                  final swatch = planColorSwatches[m['color']] ?? c.accent;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(child: Text(m['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w600))),
                          Text('${m['count']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                        ]),
                        const SizedBox(height: 4),
                        ClipRRect(borderRadius: BorderRadius.circular(999), child: LinearProgressIndicator(value: ((m['count'] ?? 0) as num) / maxPlan, minHeight: 7, color: swatch, backgroundColor: c.surface2)),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
          if (bySource.isNotEmpty) ...[
            const SizedBox(height: 16),
            _chartCard(
              context,
              'Leads by source',
              Column(
                children: bySource.entries.map((e) {
                  final frac = (e.value as num) / maxSource;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Expanded(child: Text(e.key.toString(), style: const TextStyle(fontWeight: FontWeight.w600))),
                      SizedBox(
                        width: 120,
                        child: ClipRRect(borderRadius: BorderRadius.circular(999), child: LinearProgressIndicator(value: frac.toDouble(), minHeight: 7, color: c.accent, backgroundColor: c.surface2)),
                      ),
                      const SizedBox(width: 10),
                      Text('${e.value}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                  );
                }).toList(),
              ),
            ),
          ],
          if (funnel.values.any((v) => (v as num) > 0)) ...[
            const SizedBox(height: 16),
            _chartCard(context, 'Lead funnel', Wrap(spacing: 8, runSpacing: 8, children: funnel.entries.map((e) => Chip(label: Text('${e.key}: ${e.value}'))).toList())),
          ],
        ],
      ),
    );
  }

  Widget _chartCard(BuildContext context, String title, Widget child) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
