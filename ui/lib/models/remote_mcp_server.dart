class RemoteMcpServer {
  final String id;
  final String name;
  final String endpointUrl;
  final String bearerToken;
  final Map<String, String> headers;
  final String transport;
  final bool enabled;
  final String lastHealth;
  final String? lastError;
  final int toolCount;
  final int? lastSyncedAt;

  const RemoteMcpServer({
    required this.id,
    required this.name,
    required this.endpointUrl,
    required this.bearerToken,
    this.headers = const {},
    this.transport = 'auto',
    required this.enabled,
    required this.lastHealth,
    this.lastError,
    required this.toolCount,
    this.lastSyncedAt,
  });

  factory RemoteMcpServer.fromMap(Map<dynamic, dynamic> raw) {
    return RemoteMcpServer(
      id: (raw['id'] ?? '').toString(),
      name: (raw['name'] ?? '').toString(),
      endpointUrl: (raw['endpointUrl'] ?? '').toString(),
      bearerToken: (raw['bearerToken'] ?? '').toString(),
      headers: _stringMap(raw['headers']),
      transport: (raw['transport'] ?? 'auto').toString(),
      enabled: raw['enabled'] == true,
      lastHealth: (raw['lastHealth'] ?? 'unknown').toString(),
      lastError: raw['lastError']?.toString(),
      toolCount: raw['toolCount'] is int
          ? raw['toolCount'] as int
          : int.tryParse((raw['toolCount'] ?? '0').toString()) ?? 0,
      lastSyncedAt: raw['lastSyncedAt'] is int
          ? raw['lastSyncedAt'] as int
          : int.tryParse((raw['lastSyncedAt'] ?? '').toString()),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'endpointUrl': endpointUrl,
      'bearerToken': bearerToken,
      'headers': headers,
      'transport': transport,
      'enabled': enabled,
      'lastHealth': lastHealth,
      'lastError': lastError,
      'toolCount': toolCount,
      'lastSyncedAt': lastSyncedAt,
    };
  }

  RemoteMcpServer copyWith({
    String? id,
    String? name,
    String? endpointUrl,
    String? bearerToken,
    Map<String, String>? headers,
    String? transport,
    bool? enabled,
    String? lastHealth,
    String? lastError,
    int? toolCount,
    int? lastSyncedAt,
  }) {
    return RemoteMcpServer(
      id: id ?? this.id,
      name: name ?? this.name,
      endpointUrl: endpointUrl ?? this.endpointUrl,
      bearerToken: bearerToken ?? this.bearerToken,
      headers: headers ?? this.headers,
      transport: transport ?? this.transport,
      enabled: enabled ?? this.enabled,
      lastHealth: lastHealth ?? this.lastHealth,
      lastError: lastError ?? this.lastError,
      toolCount: toolCount ?? this.toolCount,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }

  static Map<String, String> _stringMap(dynamic value) {
    if (value is! Map) return const {};
    return <String, String>{
      for (final entry in value.entries)
        entry.key.toString(): entry.value?.toString() ?? '',
    };
  }
}

/// Headers the MCP transport sets itself, so a configured value never applies.
const Set<String> _reservedMcpHeaders = {
  'host',
  'content-length',
  'content-type',
  'accept',
  'mcp-protocol-version',
  'mcp-session-id',
  'mcp-method',
  'mcp-name',
};

final RegExp _headerNamePattern = RegExp(r"^[!#$%&'*+.^_`|~0-9A-Za-z-]+$");
final RegExp _headerValuePattern = RegExp(r'^[\t\x20-\x7E]*$');

final RegExp _secretHeaderName = RegExp(
  'key|token|secret|auth|cookie|password',
  caseSensitive: false,
);
const String _maskedHeaderValue = '••••••••';

/// [headers] as they may be shown: a value that grants access stays hidden.
Map<String, String> maskMcpHeaders(Map<String, String> headers) => {
  for (final MapEntry(:key, :value) in headers.entries)
    key: value.isNotEmpty && _secretHeaderName.hasMatch(key)
        ? _maskedHeaderValue
        : value,
};

String formatMcpHeaderLines(Map<String, String> headers) =>
    headers.entries.map((entry) => '${entry.key}: ${entry.value}').join('\n');

/// Parses one `Name: value` header per line. [invalidLine] is the 1-based
/// number of the first line that cannot be sent as a custom header. A value
/// left masked keeps the one in [stored].
({Map<String, String> headers, int? invalidLine}) parseMcpHeaderLines(
  String text, {
  Map<String, String> stored = const {},
}) {
  final headers = <String, String>{};
  final lines = text.split('\n');
  for (var index = 0; index < lines.length; index++) {
    final line = lines[index].trim();
    if (line.isEmpty) continue;
    final separator = line.indexOf(':');
    final name = separator < 0 ? '' : line.substring(0, separator).trim();
    final typed = line.substring(separator + 1).trim();
    final value = typed == _maskedHeaderValue ? stored[name] ?? typed : typed;
    final normalizedName = name.toLowerCase();
    if (!_headerNamePattern.hasMatch(name) ||
        !_headerValuePattern.hasMatch(value) ||
        _reservedMcpHeaders.contains(normalizedName) ||
        normalizedName.startsWith('mcp-param-')) {
      return (headers: const {}, invalidLine: index + 1);
    }
    headers[name] = value;
  }
  return (headers: headers, invalidLine: null);
}
