import 'dart:async';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/api_error.dart';
import '../../../core/app_config.dart';
import '../../../staff_api_client.dart';
import '../../../theme.dart';
import 'kiosk_screen.dart';

/// Rotating + static check-in QR codes (checkin.ts /qr, /qr/static) and the
/// entry point into kiosk mode. The server returns only a token — the scannable
/// URL (/c/:token) is built client-side against apps/web's own base URL.
class QrTab extends StatefulWidget {
  const QrTab({super.key});
  @override
  State<QrTab> createState() => _QrTabState();
}

class _QrTabState extends State<QrTab> {
  String? _rotatingToken;
  String? _staticToken;
  bool _enabled = true;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadRotating();
    _loadStatic();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadRotating() async {
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/checkin/qr');
      if (!mounted) return;
      setState(() {
        _enabled = r['enabled'] == true;
        _rotatingToken = r['token'] as String?;
      });
      final refresh = (r['refreshInSec'] as num?)?.toInt() ?? 45;
      _timer?.cancel();
      _timer = Timer(Duration(seconds: refresh), _loadRotating);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _loadStatic() async {
    try {
      final r = await StaffApiClient.instance.get<Map<String, dynamic>>('/checkin/qr/static');
      if (mounted) setState(() => _staticToken = r['token'] as String?);
    } on ApiError catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_enabled) return Center(child: Text('QR check-in is turned off for this gym.', style: TextStyle(color: c.muted)));
    if (_error != null) return Center(child: Text(_error!, style: TextStyle(color: c.danger)));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Live check-in QR (redraws automatically)', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        if (_rotatingToken != null) Center(child: QrImageView(data: AppConfig.checkinUrl(_rotatingToken!), size: 220)),
        const SizedBox(height: 24),
        Text('Printable counter sticker (fixed)', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        if (_staticToken != null) Center(child: QrImageView(data: AppConfig.checkinUrl(_staticToken!), size: 160)),
        const SizedBox(height: 32),
        FilledButton.icon(
          icon: const Icon(Icons.tablet_mac_outlined),
          label: const Text('Turn this device into a kiosk'),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KioskScreen())),
        ),
      ],
    );
  }
}
