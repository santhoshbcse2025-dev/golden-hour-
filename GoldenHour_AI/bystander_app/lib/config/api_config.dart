import 'package:flutter/foundation.dart';

/// Centralized backend URL configuration (never stores API keys in Flutter).
class ApiConfig {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static String? _overrideBaseUrl;

  static void setBaseUrl(String url) {
    final cleaned = url.trim().replaceAll(RegExp(r'/+$'), '');
    _overrideBaseUrl = cleaned.isEmpty ? null : cleaned;
  }

  static String get baseUrl {
    if (_overrideBaseUrl != null && _overrideBaseUrl!.isNotEmpty) {
      return _overrideBaseUrl!;
    }
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      // Default to 127.0.0.1 for USB adb reverse; emulators can switch to 10.0.2.2 in Server Settings.
      return 'http://127.0.0.1:8010';
    }
    return 'http://localhost:8010';
  }
}
