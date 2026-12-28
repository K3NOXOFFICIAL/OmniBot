import 'package:ui/models/remote_mcp_server.dart';

/// A public MCP service that works over Streamable HTTP without an account,
/// API key or OAuth login.
class RemoteMcpPreset {
  final String name;
  final String endpointUrl;
  final String descriptionEn;
  final String descriptionZh;

  const RemoteMcpPreset({
    required this.name,
    required this.endpointUrl,
    required this.descriptionEn,
    required this.descriptionZh,
  });

  bool isAddedTo(Iterable<RemoteMcpServer> servers) =>
      servers.any((server) => _key(server.endpointUrl) == _key(endpointUrl));

  /// Presets are saved disabled: the user decides when agents may use them.
  RemoteMcpServer toServer() => RemoteMcpServer(
    id: '',
    name: name,
    endpointUrl: endpointUrl,
    bearerToken: '',
    transport: 'http',
    enabled: false,
    lastHealth: 'unknown',
    toolCount: 0,
  );

  static String _key(String url) =>
      url.trim().toLowerCase().replaceFirst(RegExp(r'/+$'), '');
}

const List<RemoteMcpPreset> remoteMcpPresets = [
  RemoteMcpPreset(
    name: 'DeepWiki',
    endpointUrl: 'https://mcp.deepwiki.com/mcp',
    descriptionEn: 'Ask questions about public GitHub repositories',
    descriptionZh: '查询公开 GitHub 仓库的文档并提问',
  ),
  RemoteMcpPreset(
    name: 'Microsoft Learn',
    endpointUrl: 'https://learn.microsoft.com/api/mcp',
    descriptionEn: 'Search official Microsoft and Azure docs',
    descriptionZh: '搜索微软与 Azure 官方文档',
  ),
  RemoteMcpPreset(
    name: 'Cloudflare Docs',
    endpointUrl: 'https://docs.mcp.cloudflare.com/mcp',
    descriptionEn: 'Search the Cloudflare developer docs',
    descriptionZh: '搜索 Cloudflare 开发者文档',
  ),
  RemoteMcpPreset(
    name: 'GitMCP',
    endpointUrl: 'https://gitmcp.io/docs',
    descriptionEn: 'Read docs and search code in public GitHub projects',
    descriptionZh: '读取公开 GitHub 项目的文档并搜索代码',
  ),
  RemoteMcpPreset(
    name: 'Context7',
    endpointUrl: 'https://mcp.context7.com/mcp',
    descriptionEn: 'Up-to-date library docs and code examples',
    descriptionZh: '获取最新的开发库文档与代码示例',
  ),
];
