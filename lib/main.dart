import 'package:flutter/material.dart';
import 'api_client.dart';
import 'app_theme_mode.dart';
import 'auth_store.dart';
import 'staff_api_client.dart';
import 'theme.dart';
import 'screens/login_screen.dart';
import 'screens/home_shell.dart';
import 'screens/staff/staff_home_shell.dart';
import 'screens/staff/staff_session.dart';

/// Lets StaffApiClient force a navigation back to the login screen on a 401
/// (session expired/revoked) without needing a BuildContext of its own.
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Android's default stretch-overscroll indicator visibly warps rounded-corner
/// cards and buttons near the scroll edge mid-gesture. Plain clamping scrolling
/// (no stretch, no glow) keeps every card's corners and button shapes stable.
class _NoStretchScrollBehavior extends MaterialScrollBehavior {
  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => const ClampingScrollPhysics();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppThemeMode.instance.load();
  runApp(const RepwiseMemberApp());
}

class RepwiseMemberApp extends StatelessWidget {
  const RepwiseMemberApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppThemeMode.instance.mode,
      builder: (context, mode, _) => MaterialApp(
        navigatorKey: rootNavigatorKey,
        title: 'Repwise',
        debugShowCheckedModeBanner: false,
        scrollBehavior: _NoStretchScrollBehavior(),
        theme: repwiseLightTheme(),
        darkTheme: repwiseDarkTheme(),
        themeMode: mode,
        home: const _SplashGate(),
      ),
    );
  }
}

/// Resolves to the signed-in shell straight away if the persisted member
/// cookie is still valid, otherwise falls back to the sign-in screen.
class _SplashGate extends StatefulWidget {
  const _SplashGate();
  @override
  State<_SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<_SplashGate> {
  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final next = await _resolveStartScreen();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => next));
  }

  Future<Widget> _resolveStartScreen() async {
    final staffToken = await AuthStore.instance.readStaffToken();
    if (staffToken != null) {
      try {
        final me = await StaffApiClient.instance.get<Map<String, dynamic>>('/auth/me');
        StaffSession.instance.hydrate(me);
        return const StaffHomeShell();
      } catch (_) {
        await AuthStore.instance.clearStaffToken();
      }
    }
    try {
      await ApiClient.instance.get('/me');
      return const HomeShell();
    } catch (_) {
      return const LoginScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
