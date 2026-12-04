import 'config_stub.dart'
    if (dart.library.js_interop) 'config_web.dart' as platform_config;

class AppConfig {
  static const String _nativeApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  static String get apiBaseUrl =>
      platform_config.runtimeApiBaseUrl ?? _nativeApiBaseUrl;
}
