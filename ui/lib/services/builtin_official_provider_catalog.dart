class BuiltinOfficialProviderDefinition {
  const BuiltinOfficialProviderDefinition({
    required this.key,
    required this.label,
    required this.baseUrl,
    required this.protocolType,
    required this.wireApi,
    required this.host,
  });

  final String key;
  final String label;
  final String baseUrl;
  final String protocolType;
  final String wireApi;
  final String host;

  bool matchesBaseUrl(String value) {
    final candidate = BuiltinOfficialProviderCatalog._normalizeCandidate(value);
    if (candidate == null) {
      return false;
    }
    return candidate.host.toLowerCase() == host &&
        (candidate.path.isEmpty || candidate.path == '/v1');
  }
}

/// A preset the native layer stores with sourceType `custom`, so a saved
/// profile can only be recognised again by its base URL.
class UrlIdentifiedProviderDefinition {
  const UrlIdentifiedProviderDefinition({
    required this.key,
    required this.paths,
    this.host,
    this.port = 443,
    this.requiresApiKey = true,
  });

  final String key;

  /// Exact host over https; null for a self-hosted server, which is
  /// recognised by [port] alone because the user chooses the host.
  final String? host;
  final int port;
  final List<String> paths;
  final bool requiresApiKey;

  bool matchesBaseUrl(String value) {
    final uri = Uri.tryParse(value.trim().replaceAll(RegExp(r'/+$'), ''));
    if (uri == null || uri.host.isEmpty || uri.hasQuery || uri.hasFragment) {
      return false;
    }
    final originMatches = host == null
        ? uri.scheme == 'http' || uri.scheme == 'https'
        : uri.scheme == 'https' && uri.host == host;
    return originMatches && uri.port == port && paths.contains(uri.path);
  }
}

class BuiltinOfficialProviderCatalog {
  static const String customKey = 'custom';

  static const List<UrlIdentifiedProviderDefinition> urlIdentifiedProviders =
      <UrlIdentifiedProviderDefinition>[
        UrlIdentifiedProviderDefinition(
          key: 'openrouter',
          host: 'openrouter.ai',
          paths: ['/api/v1'],
        ),
        UrlIdentifiedProviderDefinition(
          key: 'groq',
          host: 'api.groq.com',
          paths: ['/openai/v1'],
        ),
        UrlIdentifiedProviderDefinition(
          key: 'mistral',
          host: 'api.mistral.ai',
          paths: ['', '/v1'],
        ),
        UrlIdentifiedProviderDefinition(
          key: 'xai',
          host: 'api.x.ai',
          paths: ['', '/v1'],
        ),
        UrlIdentifiedProviderDefinition(
          key: 'ollama',
          port: 11434,
          paths: ['', '/v1'],
          requiresApiKey: false,
        ),
      ];

  static UrlIdentifiedProviderDefinition? findByUrl(String baseUrl) {
    for (final provider in urlIdentifiedProviders) {
      if (provider.matchesBaseUrl(baseUrl)) {
        return provider;
      }
    }
    return null;
  }

  /// Whether a profile belongs to a hosted preset that cannot work without
  /// credentials. Other custom endpoints may intentionally be anonymous.
  static bool requiresCredentials({
    required String sourceType,
    required String baseUrl,
  }) {
    if (findByKey(sourceType) != null) {
      return true;
    }
    return sourceType == customKey &&
        (findByUrl(baseUrl)?.requiresApiKey ?? false);
  }

  static const List<BuiltinOfficialProviderDefinition> providers =
      <BuiltinOfficialProviderDefinition>[
        BuiltinOfficialProviderDefinition(
          key: 'deepseek',
          label: 'DeepSeek',
          baseUrl: 'https://api.deepseek.com',
          protocolType: 'deepseek',
          wireApi: 'chat_completions',
          host: 'api.deepseek.com',
        ),
        BuiltinOfficialProviderDefinition(
          key: 'mimo',
          label: 'Mimo',
          baseUrl: 'https://api.xiaomimimo.com/v1',
          protocolType: 'openai_compatible',
          wireApi: 'chat_completions',
          host: 'api.xiaomimimo.com',
        ),
        BuiltinOfficialProviderDefinition(
          key: 'moonshot',
          label: 'Kimi',
          baseUrl: 'https://api.moonshot.cn/v1',
          protocolType: 'openai_compatible',
          wireApi: 'chat_completions',
          host: 'api.moonshot.cn',
        ),
        BuiltinOfficialProviderDefinition(
          key: 'minimax',
          label: 'MiniMax',
          baseUrl: 'https://api.minimaxi.com/v1',
          protocolType: 'openai_compatible',
          wireApi: 'chat_completions',
          host: 'api.minimaxi.com',
        ),
        BuiltinOfficialProviderDefinition(
          key: 'bailian',
          label: '阿里百炼',
          baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
          protocolType: 'openai_compatible',
          wireApi: 'chat_completions',
          host: 'dashscope.aliyuncs.com',
        ),
      ];

  static BuiltinOfficialProviderDefinition? findByKey(String value) {
    final normalized = value.trim().toLowerCase();
    for (final provider in providers) {
      if (provider.key == normalized) {
        return provider;
      }
    }
    return null;
  }

  static String labelFor(String key) {
    return findByKey(key)?.label ?? 'Custom';
  }

  static String inferKey({
    required String sourceType,
    required String baseUrl,
    required String protocolType,
    required String wireApi,
  }) {
    final normalizedSourceType = sourceType.trim().toLowerCase();
    final bySourceType = findByKey(normalizedSourceType);
    if (bySourceType != null) {
      return bySourceType.key;
    }
    for (final provider in providers) {
      if (provider.matchesBaseUrl(baseUrl)) {
        return provider.key;
      }
    }
    if (protocolType.trim().toLowerCase() == 'deepseek') {
      return 'deepseek';
    }
    return customKey;
  }

  static Uri? _normalizeCandidate(String value) {
    var normalized = value.trim();
    if (normalized.isEmpty) {
      return null;
    }
    if (normalized.endsWith('#')) {
      normalized = normalized.substring(0, normalized.length - 1).trim();
    }
    normalized = normalized.replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(normalized);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      return null;
    }
    if (uri.scheme != 'https') {
      return null;
    }
    return uri;
  }
}
