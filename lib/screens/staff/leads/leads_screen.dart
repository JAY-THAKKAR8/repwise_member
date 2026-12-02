import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../format.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import '../members/admission_screen.dart';
import 'add_lead_sheet.dart';
import 'lead_detail_sheet.dart';
import 'leads_cubit.dart';
import 'leads_repository.dart';

const leadStages = ['new', 'contacted', 'trial', 'won', 'lost'];
const leadStageLabels = {'new': 'New', 'contacted': 'Contacted', 'trial': 'Trial', 'won': 'Joined', 'lost': 'Lost'};
const _nextStageLabel = {'new': 'Mark contacted', 'contacted': 'Mark trial', 'trial': 'Mark joined'};
const _nextStage = {'new': 'contacted', 'contacted': 'trial'};

/// Leads — phone/narrow gets a filterable card list (Call/WhatsApp/next-stage
/// action per card); tablet+ gets the Kanban board (drag between columns) plus
/// "Top referrers" and "This month" panels, matching the mockup pack exactly
/// for each breakpoint. Backed by leads.ts; 'won' can't be set by PATCH — the
/// "Mark joined" action on a trial card opens admission with leadId instead.
/// Bloc/Cubit-converted.
class LeadsScreen extends StatelessWidget {
  // Overridable only so widget tests can inject a mock repository instead of
  // hitting StaffApiClient; production call sites never pass this.
  final LeadsRepository repository;
  const LeadsScreen({super.key, this.repository = const LeadsRepository()});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LeadsCubit(repository)..load(),
      child: const _LeadsView(),
    );
  }
}

class _LeadsView extends StatelessWidget {
  const _LeadsView();

  Future<void> _advance(BuildContext context, Map<String, dynamic> lead) async {
    final cubit = context.read<LeadsCubit>();
    final stage = lead['stage']?.toString();
    if (stage == 'trial') {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AdmissionScreen(leadId: lead['_id'].toString(), prefillName: lead['name']?.toString(), prefillPhone: lead['phone']?.toString())));
      cubit.load();
      return;
    }
    final next = _nextStage[stage];
    if (next != null) await cubit.moveStage(lead['_id'].toString(), next);
  }

  String _relativeDay(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    final today = DateTime.now();
    final diff = DateTime(d.year, d.month, d.day).difference(DateTime(today.year, today.month, today.day)).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff < 0) return 'Overdue';
    if (diff < 7) return const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1];
    return formatDate(iso);
  }

  String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1).replaceAll('-', ' ');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<LeadsCubit, LeadsState>(
      listenWhen: (prev, next) => prev.snackbarError != next.snackbarError && next.snackbarError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.snackbarError!)));
        context.read<LeadsCubit>().clearSnackbarError();
      },
      builder: (context, state) {
        final cubit = context.read<LeadsCubit>();
        if (state.loading && state.firstLoad) return const Center(child: CircularProgressIndicator());
        if (state.error != null && state.firstLoad) return Center(child: Text(state.error!, style: TextStyle(color: c.danger)));
        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 700;
            return Scaffold(
              floatingActionButton: FloatingActionButton.extended(
                heroTag: 'leads-fab',
                backgroundColor: RepwiseColors.lime,
                foregroundColor: RepwiseColors.plum,
                onPressed: () async {
                  final added = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const AddLeadSheet()));
                  if (added == true) cubit.load();
                },
                icon: const Icon(Icons.add),
                label: const Text('Add enquiry', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
              body: RefreshIndicator(onRefresh: cubit.load, child: isWide ? _wideBody(context, c, state, cubit) : _narrowBody(context, c, state, cubit)),
            );
          },
        );
      },
    );
  }

  Widget _narrowBody(BuildContext context, RepwiseColorSet c, LeadsState state, LeadsCubit cubit) {
    final openCount = state.items.where((l) => (l as Map)['stage'] != 'won' && l['stage'] != 'lost').length;
    final trialsToday = state.items.where((l) => (l as Map)['stage'] == 'trial').length;
    final filtered = state.items.where((l) => (l as Map)['stage'] == state.filter).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
      children: [
        const Text('Leads', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
        Text('$openCount open · $trialsToday trials today', style: TextStyle(color: c.muted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 16),
        TextField(
          decoration: const InputDecoration(hintText: 'Search by name, phone or code', prefixIcon: Icon(Icons.search)),
          onChanged: cubit.setSearch,
        ),
        const SizedBox(height: 8),
        DateRangeButton(from: state.from, to: state.to, onChanged: (r) => cubit.setDateRange(r.from, r.to)),
        const SizedBox(height: 12),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: ['new', 'contacted', 'trial', 'won'].map((s) {
              final count = state.items.where((l) => (l as Map)['stage'] == s).length;
              final selected = state.filter == s;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text('${leadStageLabels[s]} $count'),
                  selected: selected,
                  showCheckmark: false,
                  selectedColor: RepwiseColors.plum,
                  labelStyle: TextStyle(color: selected ? Colors.white : c.ink, fontWeight: FontWeight.w700),
                  onSelected: (_) => cubit.setFilter(s),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty) const EmptyRow('Nothing here.'),
        ...filtered.map((l) => _leadCard(context, c, cubit, (l as Map).cast<String, dynamic>())),
      ],
    );
  }

  Widget _leadCard(BuildContext context, RepwiseColorSet c, LeadsCubit cubit, Map<String, dynamic> lead) {
    final notes = (lead['notes'] as List?) ?? [];
    final lastNote = notes.isNotEmpty ? (notes.last as Map)['text']?.toString() : null;
    final referredBy = (lead['referredBy'] as Map?)?['name']?.toString();
    final followUp = lead['followUpOn']?.toString();
    final nextLabel = _nextStageLabel[lead['stage']];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line), boxShadow: RepwiseShadows.card(Theme.of(context).brightness)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () async {
              final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => LeadDetailSheet(lead: lead)));
              if (changed == true) cubit.load();
            },
            child: Row(
              children: [
                InitialsAvatar(name: lead['name']?.toString() ?? ''),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(lead['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      Text(phoneIN((lead['phone'] ?? '').toString()), style: TextStyle(color: c.muted)),
                    ],
                  ),
                ),
                if (followUp != null && followUp.isNotEmpty) StatusBadge(label: _relativeDay(followUp), tone: BadgeTone.expiring),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (referredBy != null) Chip(label: Text('Referred · $referredBy'), visualDensity: VisualDensity.compact),
            if ((lead['source'] ?? '').toString().isNotEmpty) Chip(label: Text(_cap(lead['source'].toString())), visualDensity: VisualDensity.compact),
            if ((lead['interest'] ?? '').toString().isNotEmpty) Chip(label: Text(lead['interest'].toString()), visualDensity: VisualDensity.compact),
          ]),
          if (lastNote != null) ...[
            const SizedBox(height: 8),
            Text('"$lastNote"', style: TextStyle(color: c.ink2, fontStyle: FontStyle.italic, fontSize: 13)),
          ],
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: () => launchUrl(Uri.parse('tel:${lead['phone']}')), icon: const Icon(Icons.call_outlined, size: 16), label: const Text('Call'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(onPressed: () => launchUrl(Uri.parse('https://wa.me/91${lead['phone']}'), mode: LaunchMode.externalApplication), icon: Icon(Icons.chat_outlined, size: 16, color: c.ok), label: const Text('WhatsApp'))),
            if (nextLabel != null) ...[
              const SizedBox(width: 8),
              Expanded(child: ElevatedButton(onPressed: () => _advance(context, lead), child: Text(nextLabel))),
            ],
          ]),
        ],
      ),
    );
  }

  Widget _wideBody(BuildContext context, RepwiseColorSet c, LeadsState state, LeadsCubit cubit) {
    final totalThisMonth = state.items.length;
    final joined = state.items.where((l) => (l as Map)['stage'] == 'won').length;
    final conversion = totalThisMonth == 0 ? 0 : (joined / totalThisMonth * 100).round();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(hintText: 'Search by name, phone or code', prefixIcon: Icon(Icons.search)),
                onChanged: cubit.setSearch,
              ),
            ),
            const SizedBox(width: 10),
            DateRangeButton(from: state.from, to: state.to, onChanged: (r) => cubit.setDateRange(r.from, r.to)),
          ]),
          const SizedBox(height: 16),
          SizedBox(
            height: 560,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: leadStages.map((stage) => _column(context, c, state, cubit, stage)).toList()),
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(builder: (context, c2) {
            final twoCol = c2.maxWidth >= 600;
            final panels = [_referrersPanel(c, state), _thisMonthPanel(c, totalThisMonth, joined, conversion)];
            return twoCol ? Row(children: [Expanded(child: panels[0]), const SizedBox(width: 16), Expanded(child: panels[1])]) : Column(children: [panels[0], const SizedBox(height: 16), panels[1]]);
          }),
        ],
      ),
    );
  }

  Widget _referrersPanel(RepwiseColorSet c, LeadsState state) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Top referrers', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (state.referrals.isEmpty) const EmptyRow('No referrals yet.'),
          ...state.referrals.take(5).map((r) {
            final row = (r as Map).cast<String, dynamic>();
            final member = (row['member'] as Map?)?.cast<String, dynamic>();
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: InitialsAvatar(name: member?['name']?.toString() ?? '', size: 34),
              title: Text(member?['name']?.toString() ?? ''),
              trailing: Text('${row['won'] ?? 0} joined', style: const TextStyle(fontWeight: FontWeight.w700)),
            );
          }),
        ],
      ),
    );
  }

  Widget _thisMonthPanel(RepwiseColorSet c, int enquiries, int joined, int conversion) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('This month', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Row(children: [
            _stat(c, '$enquiries', 'enquiries', c.ink),
            const SizedBox(width: 20),
            _stat(c, '$joined', 'joined', c.ok),
            const SizedBox(width: 20),
            _stat(c, '$conversion%', 'conversion', c.accent),
          ]),
          const SizedBox(height: 12),
          ClipRRect(borderRadius: BorderRadius.circular(999), child: LinearProgressIndicator(value: conversion / 100, minHeight: 6, backgroundColor: c.surface2, valueColor: AlwaysStoppedAnimation(c.accent))),
        ],
      ),
    );
  }

  Widget _stat(RepwiseColorSet c, String value, String label, Color color) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: color)),
          Text(label, style: TextStyle(color: c.muted, fontSize: 12)),
        ],
      );

  Widget _column(BuildContext context, RepwiseColorSet c, LeadsState state, LeadsCubit cubit, String stage) {
    final items = state.items.where((l) => (l as Map)['stage'] == stage).toList();
    final acceptsDrop = stage != 'won';
    return SizedBox(
      width: 260,
      child: DragTarget<Map<String, dynamic>>(
        onWillAcceptWithDetails: (details) => acceptsDrop && details.data['stage'] != stage,
        onAcceptWithDetails: (details) => cubit.moveStage(details.data['_id'].toString(), stage),
        builder: (context, candidate, rejected) => Container(
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            color: candidate.isNotEmpty ? c.accentSoft : c.surface2,
            borderRadius: BorderRadius.circular(RepwiseRadius.md),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                child: Row(children: [
                  Expanded(child: Text(leadStageLabels[stage]!, style: TextStyle(fontWeight: FontWeight.w700, color: c.ink, fontSize: 15))),
                  CircleAvatar(radius: 11, backgroundColor: c.surface, child: Text('${items.length}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
                ]),
              ),
              ...items.map((l) => _kanbanCard(context, c, cubit, (l as Map).cast<String, dynamic>())),
              Container(
                margin: const EdgeInsets.all(8),
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(border: Border.all(color: c.lineStrong, style: BorderStyle.solid), borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
                child: Center(child: Text('Drop a lead here', style: TextStyle(color: c.muted, fontSize: 12))),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kanbanCard(BuildContext context, RepwiseColorSet c, LeadsCubit cubit, Map<String, dynamic> lead) {
    final followUp = lead['followUpOn']?.toString();
    final referredBy = (lead['referredBy'] as Map?)?['name']?.toString();
    final child = Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.sm), border: Border.all(color: c.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            InitialsAvatar(name: lead['name']?.toString() ?? '', size: 30),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(lead['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  Text(phoneIN((lead['phone'] ?? '').toString()), style: TextStyle(color: c.muted, fontSize: 11)),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 4, runSpacing: 4, children: [
            if (referredBy != null) Text('Referred · $referredBy', style: TextStyle(fontSize: 11, color: c.ink2, fontWeight: FontWeight.w600)),
            if ((lead['interest'] ?? '').toString().isNotEmpty) Text(lead['interest'].toString(), style: TextStyle(fontSize: 11, color: c.ink2, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            if (followUp != null && followUp.isNotEmpty) StatusBadge(label: _relativeDay(followUp), tone: BadgeTone.expiring),
            const Spacer(),
            IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.call_outlined, size: 16), onPressed: () => launchUrl(Uri.parse('tel:${lead['phone']}'))),
            IconButton(visualDensity: VisualDensity.compact, icon: Icon(Icons.chat_outlined, size: 16, color: c.ok), onPressed: () => launchUrl(Uri.parse('https://wa.me/91${lead['phone']}'), mode: LaunchMode.externalApplication)),
          ]),
        ],
      ),
    );
    final tappable = GestureDetector(
      onTap: () async {
        final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => LeadDetailSheet(lead: lead)));
        if (changed == true) cubit.load();
      },
      child: child,
    );
    if (lead['stage'] == 'won') return tappable;
    return LongPressDraggable<Map<String, dynamic>>(
      data: lead,
      feedback: Material(elevation: 4, borderRadius: BorderRadius.circular(RepwiseRadius.md), child: SizedBox(width: 240, child: child)),
      childWhenDragging: Opacity(opacity: 0.3, child: child),
      child: tappable,
    );
  }
}
