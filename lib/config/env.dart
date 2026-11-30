import 'package:flutter/foundation.dart';

class EnvConfig {
  static String normalizeApiUrl(String url) {
    var trimmed = url.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    if (!trimmed.endsWith('/api')) {
      trimmed = '$trimmed/api';
    }
    return trimmed;
  }

  static String get apiBaseUrl {
    // 1. Check compile-time environment variable (--dart-define=API_BASE_URL=...)
    const dartDefineUrl = String.fromEnvironment('API_BASE_URL');
    if (dartDefineUrl.trim().isNotEmpty) {
      final url = dartDefineUrl.trim();
      if (kIsWeb && url.contains('10.0.2.2')) {
        return normalizeApiUrl(url.replaceAll('10.0.2.2', 'localhost'));
      }
      return normalizeApiUrl(url);
    }

    // 2. Fallback based on runtime platform (strictly guarded by kDebugMode)
    if (kDebugMode) {
      if (kIsWeb) {
        return 'http://localhost:5000/api';
      }
      if (defaultTargetPlatform == TargetPlatform.android) {
        return 'http://10.0.2.2:5000/api';
      }
      return 'http://localhost:5000/api';
    }

    // In release mode without dart-define, return empty string so app runs offline gracefully
    return '';
  }

  static String get appName {
    const dartDefineName = String.fromEnvironment('APP_NAME');
    if (dartDefineName.isNotEmpty) return dartDefineName;
    return 'দিশারী';
  }

  /// Google Gemini API Key from --dart-define=GEMINI_API_KEY=...
  /// (Client-side key fallback. Note: for production, requests should proxy through backend.)
  static String get geminiApiKey {
    const dartDefineKey = String.fromEnvironment('GEMINI_API_KEY');
    return dartDefineKey.trim();
  }

  /// Configurable Gemini models list from --dart-define=GEMINI_MODELS=model1,model2
  /// Defaults to latest recommended official Gemini models.
  static List<String> get geminiModels {
    const dartDefineModels = String.fromEnvironment('GEMINI_MODELS');
    if (dartDefineModels.trim().isNotEmpty) {
      return dartDefineModels
          .split(',')
          .map((m) => m.trim())
          .where((m) => m.isNotEmpty)
          .toList();
    }
    return const [
      'gemini-2.5-flash',
      'gemini-2.0-flash',
      'gemini-1.5-flash',
    ];
  }

  /// n8n Webhook URL for image extraction from --dart-define=N8N_WEBHOOK_URL=...
  static String get n8nWebhookUrl {
    const dartDefineUrl = String.fromEnvironment('N8N_WEBHOOK_URL');
    if (dartDefineUrl.isNotEmpty) return dartDefineUrl;

    if (kDebugMode) {
      if (kIsWeb) {
        return 'http://localhost:5678/webhook/extract-image';
      }
      if (defaultTargetPlatform == TargetPlatform.android) {
        return 'http://10.0.2.2:5678/webhook/extract-image';
      }
      return 'http://localhost:5678/webhook/extract-image';
    }

    return '';
  }

  /// Returns true if Gemini direct API key is configured
  static bool get hasAiConfigured {
    return geminiApiKey.isNotEmpty;
  }
}
