import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import '../../../core/authed_image.dart';
import '../../../theme.dart';
import '../../../widgets/common.dart';
import '../staff_session.dart';
import 'member_detail_cubit.dart';

/// Consent forms, body-measurement history and photo attachments — mirrors
/// apps/web/src/app/(app)/members/[id]/page.tsx's "Documents" tab. Pushed as
/// its own screen (sharing the parent's MemberDetailCubit via
/// BlocProvider.value) rather than an in-page tab, since the Flutter member
/// detail screen is a single scrolling page, not a tabbed one.
class MemberDocumentsScreen extends StatefulWidget {
  const MemberDocumentsScreen({super.key});

  @override
  State<MemberDocumentsScreen> createState() => _MemberDocumentsScreenState();
}

class _MemberDocumentsScreenState extends State<MemberDocumentsScreen> {
  final _dateCtrl = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 10));
  final _weightCtrl = TextEditingController();
  final _bodyFatCtrl = TextEditingController();
  final _muscleCtrl = TextEditingController();
  final _attNameCtrl = TextEditingController();
  bool _resizing = false;

  @override
  void dispose() {
    _dateCtrl.dispose();
    _weightCtrl.dispose();
    _bodyFatCtrl.dispose();
    _muscleCtrl.dispose();
    _attNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _addMeasurement() async {
    final cubit = context.read<MemberDetailCubit>();
    await cubit.addMeasurement(
      date: _dateCtrl.text.trim(),
      weightKg: double.tryParse(_weightCtrl.text),
      bodyFatPct: double.tryParse(_bodyFatCtrl.text),
      muscleMassPct: double.tryParse(_muscleCtrl.text),
    );
    _weightCtrl.clear();
    _bodyFatCtrl.clear();
    _muscleCtrl.clear();
  }

  Future<void> _addAttachment() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 95);
    if (picked == null) return;
    setState(() => _resizing = true);
    try {
      final bytes = await picked.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return;
      final side = decoded.width < decoded.height ? decoded.width : decoded.height;
      final cropped = img.copyCrop(decoded, x: (decoded.width - side) ~/ 2, y: (decoded.height - side) ~/ 2, width: side, height: side);
      final resized = img.copyResize(cropped, width: 640, height: 640);
      final jpgBytes = img.encodeJpg(resized, quality: 85);
      if (!mounted) return;
      final name = _attNameCtrl.text.trim().isEmpty ? 'Attachment' : _attNameCtrl.text.trim();
      await context.read<MemberDetailCubit>().addAttachment(name, 'data:image/jpeg;base64,${base64Encode(jpgBytes)}');
      _attNameCtrl.clear();
    } finally {
      if (mounted) setState(() => _resizing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final canWrite = StaffSession.instance.can('members.write');
    return BlocBuilder<MemberDetailCubit, MemberDetailState>(
      builder: (context, state) {
        final data = state.data;
        final member = data != null ? (data['member'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
        final consent = (member['consent'] as Map?)?.cast<String, dynamic>() ?? {};
        final healthDeclaration = (consent['healthDeclaration'] as Map?)?.cast<String, dynamic>();
        final liabilityWaiver = (consent['liabilityWaiver'] as Map?)?.cast<String, dynamic>();
        final attachments = data != null ? (data['attachments'] as List?) ?? [] : [];
        final measurements = data != null ? (data['measurements'] as List?) ?? [] : [];

        return Scaffold(
          appBar: AppBar(title: const Text('Documents')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _section(
                c,
                'Consent forms',
                null,
                [
                  _consentRow(c, 'Health declaration', healthDeclaration, canWrite, (v) => context.read<MemberDetailCubit>().updateConsent(healthDeclaration: v)),
                  const Divider(height: 1),
                  _consentRow(c, 'Liability waiver', liabilityWaiver, canWrite, (v) => context.read<MemberDetailCubit>().updateConsent(liabilityWaiver: v)),
                ],
              ),
              const SizedBox(height: 16),
              _section(
                c,
                'Measurements',
                'Weight and body composition over time',
                [
                  if (measurements.isEmpty)
                    const Padding(padding: EdgeInsets.all(16), child: EmptyRow('No measurements logged yet.'))
                  else ...[
                    _weightTrend(c, measurements),
                    ...measurements.reversed.map((e) {
                      final mm = (e as Map).cast<String, dynamic>();
                      final parts = [
                        if (mm['weightKg'] != null) '${mm['weightKg']} kg',
                        if (mm['bodyFatPct'] != null) '${mm['bodyFatPct']}% fat',
                        if (mm['muscleMassPct'] != null) '${mm['muscleMassPct']}% muscle',
                      ].join(' · ');
                      return ListTile(
                        dense: true,
                        title: Text(mm['date']?.toString() ?? ''),
                        subtitle: Text(parts),
                        trailing: canWrite
                            ? IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => context.read<MemberDetailCubit>().removeMeasurement(mm['_id'].toString()))
                            : null,
                      );
                    }),
                  ],
                  if (canWrite)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(width: 110, child: TextField(controller: _dateCtrl, decoration: const InputDecoration(labelText: 'Date', isDense: true))),
                          SizedBox(width: 80, child: TextField(controller: _weightCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Weight kg', isDense: true))),
                          SizedBox(width: 80, child: TextField(controller: _bodyFatCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Fat %', isDense: true))),
                          SizedBox(width: 80, child: TextField(controller: _muscleCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Muscle %', isDense: true))),
                          ElevatedButton(onPressed: _addMeasurement, child: const Text('Add')),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _section(
                c,
                'Attachments',
                'Photos only — ID proof, medical certificate, etc.',
                [
                  if (attachments.isEmpty)
                    const Padding(padding: EdgeInsets.all(16), child: EmptyRow('No attachments yet.'))
                  else
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 8, mainAxisSpacing: 8),
                        itemCount: attachments.length,
                        itemBuilder: (context, i) {
                          final a = (attachments[i] as Map).cast<String, dynamic>();
                          return Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(RepwiseRadius.sm),
                                child: AuthedImage(url: a['url']?.toString() ?? '', width: double.infinity, height: double.infinity),
                              ),
                              if (canWrite)
                                Positioned(
                                  right: 2,
                                  top: 2,
                                  child: GestureDetector(
                                    onTap: () => context.read<MemberDetailCubit>().removeAttachment(a['_id'].toString()),
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                      child: const Icon(Icons.close, size: 12, color: Colors.white),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  if (canWrite)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        Expanded(child: TextField(controller: _attNameCtrl, decoration: const InputDecoration(hintText: 'Name this file (e.g. Aadhar card)', isDense: true))),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: _resizing ? null : _addAttachment,
                          icon: _resizing ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.camera_alt_outlined, size: 16),
                          label: const Text('Upload'),
                        ),
                      ]),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _section(RepwiseColorSet c, String title, String? sub, List<Widget> children) {
    return Container(
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(RepwiseRadius.md), border: Border.all(color: c.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                if (sub != null) Text(sub, style: TextStyle(color: c.muted, fontSize: 12)),
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _consentRow(RepwiseColorSet c, String label, Map<String, dynamic>? given, bool canWrite, void Function(bool) onChanged) {
    final signed = given?['given'] == true;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              Text(signed ? 'Signed' : 'Not signed yet', style: TextStyle(color: c.muted, fontSize: 12)),
            ],
          ),
        ),
        Switch(value: signed, onChanged: canWrite ? onChanged : null),
      ]),
    );
  }

  Widget _weightTrend(RepwiseColorSet c, List<dynamic> measurements) {
    final pts = measurements.where((e) => (e as Map)['weightKg'] != null).map((e) => ((e as Map)['weightKg'] as num).toDouble()).toList();
    if (pts.length < 2) return const SizedBox.shrink();
    final min = pts.reduce((a, b) => a < b ? a : b);
    final max = pts.reduce((a, b) => a > b ? a : b);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 32,
            child: LineChart(LineChartData(
              gridData: const FlGridData(show: false),
              titlesData: const FlTitlesData(show: false),
              borderData: FlBorderData(show: false),
              lineTouchData: const LineTouchData(enabled: false),
              lineBarsData: [
                LineChartBarData(
                  spots: pts.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value)).toList(),
                  isCurved: false,
                  color: c.accent,
                  barWidth: 2,
                  dotData: const FlDotData(show: false),
                ),
              ],
            )),
          ),
          Text('Weight: $min–$max kg over ${pts.length} readings', style: TextStyle(color: c.muted, fontSize: 11)),
        ],
      ),
    );
  }
}
