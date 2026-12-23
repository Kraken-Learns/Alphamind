import 'package:flutter/foundation.dart';

class AppConfig {
  // Web is served behind Nginx, which proxies /api to the Railway API service.
  // Native builds can override this with --dart-define=API_BASE_URL=https://...
  static const _configuredApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000',
  );

  static String get apiBaseUrl => kIsWeb ? '' : _configuredApiBaseUrl;
}
