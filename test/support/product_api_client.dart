import 'dart:convert';

import 'package:http/http.dart' as http;

import 'fake_login_flow_server.dart';

/// A product's API in front of the fake server, as `SignInGateway` of
/// `loginflow_sdk` behaves: it forwards what it receives untouched and serves
/// the discovery document with its own addresses. Anything sent elsewhere is
/// recorded and never delivered.
class ProductApiClient extends http.BaseClient {
  ProductApiClient(this.server);

  static final Uri address = Uri.parse('https://api.acme.example');

  final FakeLoginFlowServer server;
  final http.Client _inner = http.Client();

  /// Everything the app requested, in order.
  final List<http.BaseRequest> requests = <http.BaseRequest>[];

  /// Endpoints left at LoginFlow's address, as a misconfigured gateway would.
  Set<String> leakedEndpoints = const <String>{};

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    if (request.url.origin != address.origin) {
      throw http.ClientException('not the product API', request.url);
    }
    final issuer = server.issuer;
    final forwarded = http.Request(
      request.method,
      request.url.replace(
        scheme: issuer.scheme,
        host: issuer.host,
        port: issuer.port,
      ),
    )..headers.addAll(request.headers);
    forwarded.bodyBytes = await request.finalize().toBytes();
    final response = await http.Response.fromStream(
      await _inner.send(forwarded),
    );
    final isDiscovery = request.url.path.endsWith('/openid-configuration');
    final body = isDiscovery
        ? utf8.encode(jsonEncode(_withOwnAddresses(response.body)))
        : response.bodyBytes;
    final headers = Map<String, String>.of(response.headers)
      ..remove('content-length')
      ..remove('transfer-encoding');
    return http.StreamedResponse(
      Stream<List<int>>.value(body),
      response.statusCode,
      headers: headers,
      request: request,
    );
  }

  Map<String, Object?> _withOwnAddresses(String body) {
    const notForwarded = <String>{
      'issuer',
      'authorization_endpoint',
      'end_session_endpoint',
    };
    final document = jsonDecode(body) as Map<String, Object?>;
    return document.map(
      (name, value) => MapEntry<String, Object?>(
        name,
        value is String &&
                !notForwarded.contains(name) &&
                !leakedEndpoints.contains(name)
            ? value.replaceFirst(server.issuerText, address.toString())
            : value,
      ),
    );
  }
}
