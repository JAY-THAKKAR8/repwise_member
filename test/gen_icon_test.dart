// One-off generator for the app icon + splash art — NOT a real test. Run with
// `flutter test test/gen_icon_test.dart`. Captures the actual RepwiseLogoMark
// painter (same "R" + barbell as the in-app logo) as PNGs, so the generated
// app icon and splash screen are pixel-identical to the real logo instead of
// an approximation.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:repwise_member/theme.dart';

Future<void> _capture(WidgetTester tester, String path, Widget child) async {
  final key = GlobalKey();
  await tester.pumpWidget(Directionality(
    textDirection: TextDirection.ltr,
    child: RepaintBoundary(key: key, child: SizedBox(width: 1024, height: 1024, child: child)),
  ));
  await tester.pumpAndSettle();
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  // toImage()/toByteData() resolve outside FakeAsync's zone — without runAsync
  // the awaits above never complete and the test just hangs.
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    return (await image.toByteData(format: ui.ImageByteFormat.png))!;
  });
  File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('generate icon + splash assets', (tester) async {
    // No network in the test sandbox — fall back to the platform default font
    // instead of fetching Sora from fonts.gstatic.com (still a bold sans "R").
    GoogleFonts.config.allowRuntimeFetching = false;
    // flutter_test doesn't auto-load pubspec fonts (text renders as tofu boxes
    // otherwise) — register the real bundled font bytes by hand. File IO and
    // FontLoader.load() resolve outside FakeAsync's zone, same as toImage below.
    await tester.runAsync(() async {
      final fontLoader = FontLoader('Sora')..addFont(File('assets/fonts/Sora.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
      await fontLoader.load();
    });
    const outDir = 'assets/icon';
    Directory(outDir).createSync(recursive: true);

    // Full-bleed app icon (legacy Android + iOS) — opaque gradient, no pre-rounding
    // (the OS applies its own mask); flutter_launcher_icons strips alpha for iOS.
    await _capture(
      tester,
      '$outDir/icon.png',
      Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF6B3FA8), RepwiseColors.plum])),
        child: const Center(child: RepwiseLogoMark(size: 1024 * 0.62)),
      ),
    );

    // Android adaptive icon foreground — transparent background, safe-zone scaled.
    await _capture(tester, '$outDir/icon_foreground.png', const Center(child: RepwiseLogoMark(size: 1024 * 0.62)));

    // Splash screen mark, centered on flutter_native_splash's solid background color.
    await _capture(tester, '$outDir/splash_logo.png', const Center(child: RepwiseLogoMark(size: 1024 * 0.55)));

    // Android 12+ splash icon sits inside a circular mask — smaller, more padding.
    await _capture(tester, '$outDir/splash_logo_android12.png', const Center(child: RepwiseLogoMark(size: 1024 * 0.4)));
  });
}
