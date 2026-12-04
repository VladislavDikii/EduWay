import 'dart:js_interop';

@JS('window.EDUWAY_CONFIG.apiBaseUrl')
external JSString get _apiBaseUrl;

String? get runtimeApiBaseUrl => _apiBaseUrl.toDart;
