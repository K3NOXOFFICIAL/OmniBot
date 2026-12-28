import 'package:flutter_test/flutter_test.dart';
import 'package:ui/models/remote_mcp_server.dart';

void main() {
  test('preserves transport and headers through an edit round trip', () {
    final server = RemoteMcpServer.fromMap({
      'id': 'server-1',
      'name': 'MCP',
      'endpointUrl': 'https://example.com/mcp',
      'bearerToken': '',
      'headers': {'X-Tenant': 'demo'},
      'transport': 'http',
      'enabled': true,
      'lastHealth': 'healthy',
      'toolCount': 2,
    });

    final edited = server.copyWith(name: 'Edited').toMap();

    expect(edited['headers'], {'X-Tenant': 'demo'});
    expect(edited['transport'], 'http');
  });

  test('parses one custom header per line and formats them back', () {
    final parsed = parseMcpHeaderLines(
      'X-Api-Key: abc:def\n\n  X-Tenant :demo \r\nX-Empty:',
    );

    expect(parsed.invalidLine, isNull);
    expect(parsed.headers, {
      'X-Api-Key': 'abc:def',
      'X-Tenant': 'demo',
      'X-Empty': '',
    });
    expect(
      parseMcpHeaderLines(formatMcpHeaderLines(parsed.headers)).headers,
      parsed.headers,
    );
  });

  test('reports the first line that cannot be sent as a custom header', () {
    for (final line in [
      'no separator',
      ': value',
      'Bad Name: value',
      'X-Name: 值',
      'Mcp-Session-Id: abc',
      'Mcp-Param-Region: eu',
      'content-type: text/plain',
    ]) {
      final parsed = parseMcpHeaderLines('X-Ok: 1\n$line');
      expect(parsed.invalidLine, 2, reason: line);
      expect(parsed.headers, isEmpty, reason: line);
    }
  });
}
