import 'package:flutter/foundation.dart';

class AppConfig {
  // Web is served behind Nginx, which proxies /api to the Railway API service.
  // Native builds can override this with --dart-define=API_BASE_URL=https://...
  static const _configuredApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://alphamind-production-4c3731a3.up.railway.app',
  );

  static String get apiBaseUrl => kIsWeb ? '' : _configuredApiBaseUrl;
}
