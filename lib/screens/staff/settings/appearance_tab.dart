import 'package:flutter/material.dart';
import '../../../app_theme_mode.dart';

/// Theme mode picker — local-only, no API call, mirrors the web's appearance tab.
class AppearanceTab extends StatelessWidget {
  const AppearanceTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppThemeMode.instance.mode,
      builder: (context, mode, _) => RadioGroup<ThemeMode>(
        groupValue: mode,
        onChanged: (v) => AppThemeMode.instance.set(v!),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: const [
            RadioListTile<ThemeMode>(title: Text('System'), value: ThemeMode.system),
            RadioListTile<ThemeMode>(title: Text('Light'), value: ThemeMode.light),
            RadioListTile<ThemeMode>(title: Text('Dark'), value: ThemeMode.dark),
          ],
        ),
      ),
    );
  }
}
