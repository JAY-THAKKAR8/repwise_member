import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import '../../../theme.dart';
import 'gym_settings_cubit.dart';
import 'gym_settings_repository.dart';

const gstRates = [0, 5, 12, 18];

/// Gym name/address/GST fields — PATCH /settings (admin.ts), subset of a larger
/// shared endpoint also used by DeskRulesTab. Load/save Bloc/Cubit-converted;
/// field controllers stay in the View (ordinary Flutter form pattern).
///
/// Mirrors apps/web/src/app/(app)/settings/tabs/gym.tsx, including the newer
/// fields web added: logo (center-cropped 256x256 PNG, sent as a data: URL —
/// same encoding web's canvas resize produces, so the backend field is
/// literally just a string, no separate upload endpoint), social media URL,
/// Google reviews URL, GST rate, and "prices include GST".
class GymSettingsTab extends StatelessWidget {
  const GymSettingsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => GymSettingsCubit(const GymSettingsRepository())..load(),
      child: const _GymSettingsView(),
    );
  }
}

class _GymSettingsView extends StatefulWidget {
  const _GymSettingsView();
  @override
  State<_GymSettingsView> createState() => _GymSettingsViewState();
}

class _GymSettingsViewState extends State<_GymSettingsView> {
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _gstinCtrl = TextEditingController();
  final _upiCtrl = TextEditingController();
  final _socialCtrl = TextEditingController();
  final _googleReviewCtrl = TextEditingController();
  bool _gstRegistered = false;
  bool _pricesIncludeTax = false;
  int _taxRate = 5;
  String _logoUrl = '';
  bool _resizingLogo = false;
  bool _initialized = false;

  void _initFromGym(Map<String, dynamic> gym) {
    if (_initialized) return;
    _initialized = true;
    _nameCtrl.text = gym['name']?.toString() ?? '';
    _addressCtrl.text = gym['address']?.toString() ?? '';
    _cityCtrl.text = gym['city']?.toString() ?? '';
    _stateCtrl.text = gym['state']?.toString() ?? '';
    _phoneCtrl.text = gym['phone']?.toString() ?? '';
    _emailCtrl.text = gym['email']?.toString() ?? '';
    _gstinCtrl.text = gym['gstin']?.toString() ?? '';
    _upiCtrl.text = gym['upiId']?.toString() ?? '';
    _socialCtrl.text = gym['socialMediaUrl']?.toString() ?? '';
    _googleReviewCtrl.text = gym['googleReviewUrl']?.toString() ?? '';
    _gstRegistered = gym['gstRegistered'] == true;
    _pricesIncludeTax = gym['pricesIncludeTax'] == true;
    _taxRate = (gym['defaultTaxRate'] as num?)?.toInt() ?? 5;
    _logoUrl = gym['logoUrl']?.toString() ?? '';
  }

  Future<void> _pickLogo() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 95);
    if (picked == null) return;
    setState(() => _resizingLogo = true);
    try {
      final bytes = await picked.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return;
      // Center-crop to a square, then resize to 256x256 — matches web's
      // canvas-based resizeLogo() so the stored field is the same shape.
      final side = decoded.width < decoded.height ? decoded.width : decoded.height;
      final cropped = img.copyCrop(decoded, x: (decoded.width - side) ~/ 2, y: (decoded.height - side) ~/ 2, width: side, height: side);
      final resized = img.copyResize(cropped, width: 256, height: 256);
      final pngBytes = img.encodePng(resized);
      setState(() => _logoUrl = 'data:image/png;base64,${base64Encode(pngBytes)}');
    } finally {
      if (mounted) setState(() => _resizingLogo = false);
    }
  }

  Future<void> _save(BuildContext context) async {
    final cubit = context.read<GymSettingsCubit>();
    final ok = await cubit.save({
      'name': _nameCtrl.text.trim(),
      'logoUrl': _logoUrl,
      'address': _addressCtrl.text.trim(),
      'city': _cityCtrl.text.trim(),
      'state': _stateCtrl.text.trim(),
      'phone': _phoneCtrl.text.trim(),
      'email': _emailCtrl.text.trim(),
      'upiId': _upiCtrl.text.trim(),
      'socialMediaUrl': _socialCtrl.text.trim(),
      'googleReviewUrl': _googleReviewCtrl.text.trim(),
      'gstin': _gstinCtrl.text.trim(),
      'gstRegistered': _gstRegistered,
      'defaultTaxRate': _taxRate,
      'pricesIncludeTax': _pricesIncludeTax,
    });
    if (ok && context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved')));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<GymSettingsCubit, GymSettingsState>(
      builder: (context, state) {
        if (state.loading) return const Center(child: CircularProgressIndicator());
        if (state.gym == null) return Center(child: Text(state.error ?? 'Could not load', style: TextStyle(color: c.danger)));
        _initFromGym(state.gym!);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Gym details', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              _logoPicker(c),
              const SizedBox(height: 16),
              TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Gym name')),
              const SizedBox(height: 12),
              TextField(controller: _addressCtrl, decoration: const InputDecoration(labelText: 'Address')),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: TextField(controller: _cityCtrl, decoration: const InputDecoration(labelText: 'City'))),
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: _stateCtrl, decoration: const InputDecoration(labelText: 'State'))),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: TextField(controller: _phoneCtrl, decoration: const InputDecoration(labelText: 'Phone'))),
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Email'))),
              ]),
              const SizedBox(height: 12),
              TextField(controller: _upiCtrl, decoration: const InputDecoration(labelText: 'UPI ID', hintText: 'yourgym@okhdfcbank')),
              const Divider(height: 32),
              Text('Social & reviews', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text('Printed as QR codes on the check-in sticker.', style: TextStyle(color: c.muted, fontSize: 12)),
              const SizedBox(height: 12),
              TextField(controller: _socialCtrl, decoration: const InputDecoration(labelText: 'Social media URL', hintText: 'https://instagram.com/yourgym')),
              const SizedBox(height: 12),
              TextField(controller: _googleReviewCtrl, decoration: const InputDecoration(labelText: 'Google reviews URL', hintText: 'https://g.page/r/your-gym/review')),
              const Divider(height: 32),
              Text('GST & invoices', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('GST registered'),
                subtitle: const Text('Off: we issue a Bill of Supply with no tax.'),
                value: _gstRegistered,
                onChanged: (v) => setState(() => _gstRegistered = v),
              ),
              if (_gstRegistered) ...[
                TextField(controller: _gstinCtrl, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'GSTIN', hintText: '24ABCDE1234F1Z5')),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _taxRate,
                  decoration: const InputDecoration(labelText: 'GST rate on services'),
                  items: gstRates.map((r) => DropdownMenuItem(value: r, child: Text('$r%'))).toList(),
                  onChanged: (v) => setState(() => _taxRate = v ?? _taxRate),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Plan prices include GST'),
                subtitle: const Text('₹1,500 stays ₹1,500 and tax is worked out inside it.'),
                value: _pricesIncludeTax,
                onChanged: (v) => setState(() => _pricesIncludeTax = v),
              ),
              if (state.error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(state.error!, style: TextStyle(color: c.danger))),
              const SizedBox(height: 16),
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

  Widget _logoPicker(RepwiseColorSet c) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(RepwiseRadius.md)),
      child: Row(children: [
        GestureDetector(
          onTap: _resizingLogo ? null : _pickLogo,
          child: _resizingLogo
              ? const SizedBox(width: 64, height: 64, child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
              : _logoUrl.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(_decodeDataUrl(_logoUrl), width: 64, height: 64, fit: BoxFit.cover),
                    )
                  : Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(border: Border.all(color: c.lineStrong), borderRadius: BorderRadius.circular(14)),
                      child: Icon(Icons.image_outlined, color: c.muted),
                    ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Gym logo', style: TextStyle(fontWeight: FontWeight.w700)),
              Text('Shown in the sidebar and on the printed check-in sticker.', style: TextStyle(color: c.muted, fontSize: 12)),
              if (_logoUrl.isNotEmpty)
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 28), tapTargetSize: MaterialTapTargetSize.shrinkWrap, foregroundColor: c.danger),
                  onPressed: () => setState(() => _logoUrl = ''),
                  child: const Text('Remove'),
                ),
            ],
          ),
        ),
      ]),
    );
  }

  Uint8List _decodeDataUrl(String dataUrl) {
    final comma = dataUrl.indexOf(',');
    return base64Decode(comma == -1 ? dataUrl : dataUrl.substring(comma + 1));
  }
}
