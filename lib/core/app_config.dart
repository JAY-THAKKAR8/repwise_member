/// Shared by the member and staff API clients.
class AppConfig {
  /// Change this to your API's reachable address:
  ///  - Android emulator: http://10.0.2.2:4000
  ///  - iOS simulator / desktop: http://localhost:4000
  ///  - Physical device: http://&lt;your-computer-LAN-ip&gt;:4000
  static const String baseUrl = 'http://192.168.1.11:4000';

  /// Sent as X-Mobile-App-Key on staff login so the API can skip the browser-only
  /// Turnstile CAPTCHA for this app (see apps/api/src/lib/turnstile.ts).
  static const String mobileAppKey = '';

  /// Base URL of the web app (apps/web) — used only to build the /c/:token check-in
  /// QR link (apps/api's env.appUrl, not exposed by the API response). Update this
  /// to match wherever apps/web is actually served.
  static const String webAppUrl = 'http://192.168.1.11:3000';

  static String checkinUrl(String token) => '$webAppUrl/c/$token';
}
