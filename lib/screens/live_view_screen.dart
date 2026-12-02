import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../api_client.dart';
import '../core/app_config.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// The 3D "gym floor" view, same build as the web app's /portal/live-view (plain
/// three.js — nothing in the Flutter plugin ecosystem reasonably reproduces that
/// scene natively). Embedded via WebView instead of reimplemented in Dart; the
/// member's own session cookie is copied from ApiClient's cookie jar onto the web
/// app's origin first, so the page opens already signed in — no separate login.
class LiveViewScreen extends StatefulWidget {
  const LiveViewScreen({super.key});
  @override
  State<LiveViewScreen> createState() => _LiveViewScreenState();
}

class _LiveViewScreenState extends State<LiveViewScreen> {
  WebViewController? _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _setup();
  }

  Future<void> _setup() async {
    try {
      final apiUri = Uri.parse('${AppConfig.baseUrl}/api/member/');
      final cookies = await ApiClient.instance.cookiesFor(apiUri);
      final session = cookies.where((c) => c.name == 'rw_member_session').toList();
      if (session.isEmpty) {
        setState(() => _error = 'Sign in again to see the gym floor.');
        return;
      }

      final webUri = Uri.parse(AppConfig.webAppUrl);
      await WebViewCookieManager().setCookie(WebViewCookie(
        name: 'rw_member_session',
        value: session.first.value,
        domain: webUri.host,
        path: '/',
      ));

      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(RepwiseColors.bg)
        ..setNavigationDelegate(NavigationDelegate(
          onWebResourceError: (e) {
            if (!mounted) return;
            setState(() => _error = 'Could not load the gym floor (${e.description}).');
          },
        ))
        ..loadRequest(Uri.parse('${AppConfig.webAppUrl}/portal/live-view'));

      if (!mounted) return;
      setState(() => _controller = controller);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not open the gym floor. Check your connection and try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RepwiseColors.bg,
      appBar: AppBar(
        backgroundColor: RepwiseColors.surface,
        elevation: 0,
        title: const Text('Gym floor', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ErrorBanner(_error!),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _error = null;
                            _controller = null;
                          });
                          _setup();
                        },
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              )
            : _controller == null
                ? const CenteredSpinner()
                : WebViewWidget(controller: _controller!),
      ),
    );
  }
}
