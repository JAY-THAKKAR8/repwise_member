import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Same tokens as the Repwise web app (apps/web/src/app/globals.css's `@theme`),
/// so this app feels like the same product. Kept as light-only static consts for
/// backward compatibility with existing screens; new/updated screens should
/// prefer `context.colors`, which picks the right set for the current brightness.
class RepwiseColors {
  static const bg = Color(0xFFF8F6FC);
  static const surface = Color(0xFFFFFFFF);
  static const surface2 = Color(0xFFF2EDF9);
  static const surface3 = Color(0xFFE9E3F1);
  static const ink = Color(0xFF131515);
  static const ink2 = Color(0xFF3A3940);
  static const muted = Color(0xFF5E5C66);
  static const line = Color(0xFFE9E3F1);
  static const lineStrong = Color(0xFFD8CFE6);
  static const accent = Color(0xFF6B3FA0);
  static const accentStrong = Color(0xFF2B1838);
  static const accentSoft = Color(0xFFEFE7FA);
  static const plum = Color(0xFF24142F);
  static const lime = Color(0xFFC8F04B);

  static const ok = Color(0xFF00783D);
  static const okSoft = Color(0xFFE3F4EA);
  static const warn = Color(0xFF8A5A00);
  static const warnSoft = Color(0xFFFFF4D6);
  static const danger = Color(0xFFB81D31);
  static const dangerSoft = Color(0xFFFDE8EB);
}

/// One brightness's full token set — light and dark are two complete palettes,
/// not a single palette dimmed, matching the web app's `[data-theme]` approach.
class RepwiseColorSet {
  final Color bg, surface, surface2, surface3, ink, ink2, muted, line, lineStrong;
  final Color accent, accentStrong, accentSoft;
  final Color ok, okSoft, warn, warnSoft, danger, dangerSoft;
  const RepwiseColorSet({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.surface3,
    required this.ink,
    required this.ink2,
    required this.muted,
    required this.line,
    required this.lineStrong,
    required this.accent,
    required this.accentStrong,
    required this.accentSoft,
    required this.ok,
    required this.okSoft,
    required this.warn,
    required this.warnSoft,
    required this.danger,
    required this.dangerSoft,
  });

  static const light = RepwiseColorSet(
    bg: Color(0xFFF8F6FC),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF2EDF9),
    surface3: Color(0xFFE9E3F1),
    ink: Color(0xFF131515),
    ink2: Color(0xFF3A3940),
    muted: Color(0xFF5E5C66),
    line: Color(0xFFE9E3F1),
    lineStrong: Color(0xFFD8CFE6),
    accent: Color(0xFF6B3FA0),
    accentStrong: Color(0xFF2B1838),
    accentSoft: Color(0xFFEFE7FA),
    ok: Color(0xFF00783D),
    okSoft: Color(0xFFE3F4EA),
    warn: Color(0xFF8A5A00),
    warnSoft: Color(0xFFFFF4D6),
    danger: Color(0xFFB81D31),
    dangerSoft: Color(0xFFFDE8EB),
  );

  static const dark = RepwiseColorSet(
    bg: Color(0xFF160F1D),
    surface: Color(0xFF20182A),
    surface2: Color(0xFF2B2236),
    surface3: Color(0xFF342A40),
    ink: Color(0xFFF3EFF8),
    ink2: Color(0xFFD5CDE0),
    muted: Color(0xFFA9A1B5),
    line: Color(0xFF342A40),
    lineStrong: Color(0xFF433756),
    accent: Color(0xFFC9B2F0),
    accentStrong: Color(0xFFDDCBF7),
    accentSoft: Color(0xFF3A2E4A),
    ok: Color(0xFF57D68F),
    okSoft: Color(0xFF1E3A2C),
    warn: Color(0xFFFFCF5C),
    warnSoft: Color(0xFF3D3320),
    danger: Color(0xFFFF8A98),
    dangerSoft: Color(0xFF3D2228),
  );
}

extension RepwiseThemeContext on BuildContext {
  RepwiseColorSet get colors => Theme.of(this).brightness == Brightness.dark ? RepwiseColorSet.dark : RepwiseColorSet.light;
}

class RepwiseRadius {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
}

/// Soft, brand-tinted shadows (plum-tinted, not black) — mirrors the web's
/// --shadow-1/2/3. Dark mode uses plain black since a tinted shadow disappears
/// on a dark background.
class RepwiseShadows {
  static List<BoxShadow> card(Brightness b) => b == Brightness.dark
      ? [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 2))]
      : [
          BoxShadow(color: RepwiseColors.plum.withValues(alpha: 0.04), blurRadius: 2, offset: const Offset(0, 1)),
          BoxShadow(color: RepwiseColors.plum.withValues(alpha: 0.05), blurRadius: 8, offset: const Offset(0, 2)),
        ];

  static List<BoxShadow> sheet(Brightness b) => b == Brightness.dark
      ? [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 32, offset: const Offset(0, 12))]
      : [BoxShadow(color: const Color(0xFF1D2126).withValues(alpha: 0.16), blurRadius: 32, offset: const Offset(0, 12))];
}

/// Dark-plum-to-black gradients from the mockup pack — used for "hero" surfaces
/// (bottom nav, tablet rail, stat/plan cards) that stay dark in BOTH light and
/// dark app mode, unlike the rest of the UI which follows [RepwiseColorSet].
class RepwiseGradients {
  static const hero = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF3A2250), RepwiseColors.plum, Color(0xFF17101F)],
  );

  static const nav = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF2B1838), Color(0xFF1A1022)],
  );
}

ThemeData repwiseLightTheme() => _buildTheme(Brightness.light, RepwiseColorSet.light);
ThemeData repwiseDarkTheme() => _buildTheme(Brightness.dark, RepwiseColorSet.dark);

/// Kept for callers that haven't switched to light/dark yet.
ThemeData repwiseTheme() => repwiseLightTheme();

ThemeData _buildTheme(Brightness brightness, RepwiseColorSet c) {
  final base = ThemeData(useMaterial3: true, brightness: brightness);
  final body = GoogleFonts.interTextTheme(base.textTheme);
  final display = GoogleFonts.soraTextTheme(base.textTheme);
  return base.copyWith(
    scaffoldBackgroundColor: c.bg,
    colorScheme: base.colorScheme.copyWith(
      brightness: brightness,
      primary: c.accent,
      onPrimary: brightness == Brightness.dark ? RepwiseColors.plum : Colors.white,
      surface: c.surface,
      error: c.danger,
    ),
    textTheme: body
        .apply(bodyColor: c.ink, displayColor: c.ink)
        .copyWith(
          headlineSmall: display.headlineSmall?.copyWith(color: c.ink, fontWeight: FontWeight.w700, letterSpacing: -0.5),
          titleLarge: display.titleLarge?.copyWith(color: c.ink, fontWeight: FontWeight.w600),
          titleMedium: display.titleMedium?.copyWith(color: c.ink, fontWeight: FontWeight.w600),
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.ink,
      elevation: 0,
      centerTitle: false,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: GoogleFonts.sora(color: c.ink, fontWeight: FontWeight.w600, fontSize: 18),
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RepwiseRadius.md), side: BorderSide(color: c.line)),
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface2,
      labelStyle: TextStyle(color: c.muted),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(RepwiseRadius.sm), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(RepwiseRadius.sm), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(RepwiseRadius.sm), borderSide: BorderSide(color: c.accent, width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: brightness == Brightness.dark ? RepwiseColors.plum : Colors.white,
        disabledBackgroundColor: c.lineStrong,
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: brightness == Brightness.dark ? RepwiseColors.plum : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.ink,
        side: BorderSide(color: c.line),
        minimumSize: const Size.fromHeight(44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RepwiseRadius.sm)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: c.accent)),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      indicatorColor: c.accentSoft,
      // Matches the web's bottom nav exactly: active label turns accent+bold,
      // inactive stays muted (shell.tsx's `active ? 'font-semibold text-accent' : 'text-muted'`).
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final active = states.contains(WidgetState.selected);
        return TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: active ? c.accent : c.muted);
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final active = states.contains(WidgetState.selected);
        return IconThemeData(color: active ? c.accent : c.muted, size: 22);
      }),
    ),
    dividerTheme: DividerThemeData(color: c.line, thickness: 1),
  );
}

/// The web app's brand mark (apps/web/src/components/shell.tsx): a rounded
/// gradient tile (purple → plum) with a white "R" monogram and a lime
/// barbell glyph beneath it. Drawn directly rather than via an SVG asset.
class RepwiseLogo extends StatelessWidget {
  final double size;
  const RepwiseLogo({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.25),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6B3FA8), RepwiseColors.plum],
        ),
      ),
      child: CustomPaint(painter: _LogoPainter(), size: Size(size, size)),
    );
  }
}

/// Just the painted "R" + barbell mark, no rounded tile or gradient — for
/// compositing the app icon and splash screen against their own backgrounds
/// (see tool/gen_icon_test.dart), so they stay pixel-identical to the in-app logo.
class RepwiseLogoMark extends StatelessWidget {
  final double size;
  const RepwiseLogoMark({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _LogoPainter(), size: Size(size, size));
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final textPainter = TextPainter(
      // Bundled locally (assets/fonts/Sora.ttf) rather than via GoogleFonts.sora(),
      // so the logo mark never depends on a network fetch — needed for icon/splash
      // generation (test/gen_icon_test.dart) and avoids a first-launch font flash.
      text: TextSpan(text: 'R', style: TextStyle(fontFamily: 'Sora', color: Colors.white, fontWeight: FontWeight.w700, fontSize: size.height * 0.46)),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(canvas, Offset((size.width - textPainter.width) / 2, size.height * 0.16));

    final barPaint = Paint()..color = RepwiseColors.lime;
    final barY = size.height * 0.74;
    final barRect = Rect.fromCenter(center: Offset(size.width / 2, barY), width: size.width * 0.46, height: size.height * 0.07);
    canvas.drawRRect(RRect.fromRectAndRadius(barRect, Radius.circular(barRect.height / 2)), barPaint);
    for (final dx in [-1.0, 1.0]) {
      final weight = Rect.fromCenter(center: Offset(size.width / 2 + dx * size.width * 0.28, barY), width: size.width * 0.1, height: size.height * 0.16);
      canvas.drawRRect(RRect.fromRectAndRadius(weight, Radius.circular(weight.width / 2)), barPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
