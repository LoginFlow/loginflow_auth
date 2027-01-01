import 'package:logger_rs/logger_rs.dart';
import 'package:loginflow_auth/src/core/config/login_flow_clock.dart';
import 'package:loginflow_auth/src/core/discovery/discovery_document.dart';
import 'package:loginflow_auth/src/core/error/login_flow_error.dart';
import 'package:loginflow_auth/src/core/http/endpoint_security.dart';
import 'package:loginflow_auth/src/core/http/login_flow_transport.dart';
import 'package:result_controller/result_controller.dart';

/// Fetches and caches the issuer's discovery document.
class DiscoveryClient {
  DiscoveryClient({
    required this.server,
    required this.expectedIssuer,
    required this.isProductApi,
    required this.transport,
    required this.clock,
  });

  /// Cache lifetime when the response carries no `Cache-Control: max-age`.
  static const Duration defaultLifetime = Duration(hours: 1);

  /// Where the document is asked for: `LoginFlowConfig.server`.
  final Uri server;

  /// The issuer the document must state; `null` accepts the one it states,
  /// trusting [server] over TLS as it is trusted for everything else.
  final Uri? expectedIssuer;

  /// Whether [server] is a product's API: then every endpoint the library
  /// calls must be there too, so no request ever leaves for LoginFlow.
  final bool isProductApi;
  final LoginFlowTransport transport;
  final LoginFlowClock clock;

  DiscoveryDocument? _cached;
  DateTime? _expiresAt;
  String? _statedIssuer;

  /// The `iss` of the tokens: the issuer of the last document, or
  /// [expectedIssuer] before the first one.
  String? get issuerText => _statedIssuer ?? expectedIssuer?.toString();

  /// `{server}/.well-known/openid-configuration`: any trailing `/` of the
  /// server is removed before appending (OpenID Connect Discovery §4).
  Uri get configurationUri {
    final base = server.toString();
    final trimmed = base.endsWith('/')
        ? base.substring(0, base.length - 1)
        : base;
    return Uri.parse('$trimmed/.well-known/openid-configuration');
  }

  Future<Result<DiscoveryDocument, LoginFlowError>> load() async {
    final cached = _cached;
    final expiresAt = _expiresAt;
    if (cached != null &&
        expiresAt != null &&
        clock.now().isBefore(expiresAt)) {
      return Ok(cached);
    }
    if (!server.isValidIssuer || !configurationUri.isSecureOrLoopback) {
      return Err(
        const DiscoveryInvalid(
          description: 'the issuer must be https without query or fragment',
        ),
      );
    }
    final reply = await transport.getJson(configurationUri);
    return reply.flatMap((reply) {
      if (!reply.isSuccess) {
        return Err(DiscoveryInvalid(description: 'HTTP ${reply.statusCode}'));
      }
      return reply.jsonObject().flatMap((json) {
        try {
          final document = DiscoveryDocument.fromJson(json);
          return _verified(document).map((document) {
            _cached = document;
            _statedIssuer = document.issuer;
            _expiresAt = clock.now().add(reply.maxAge ?? defaultLifetime);
            return document;
          });
        } on FormatException catch (error) {
          return Err(DiscoveryInvalid(description: error.message));
        }
      });
    });
  }

  Result<DiscoveryDocument, LoginFlowError> _verified(
    DiscoveryDocument document,
  ) {
    final expected = expectedIssuer?.toString();
    if (expected != null && document.issuer != expected) {
      Log.w('Discovery issuer ${document.issuer} differs from $expected.');
      return Err(
        const DiscoveryInvalid(
          description: 'issuer does not match the configured issuer',
        ),
      );
    }
    if (isProductApi &&
        !document.calledEndpoints.every(
          (endpoint) => endpoint.origin == server.origin,
        )) {
      return Err(
        const DiscoveryInvalid(
          description: 'an endpoint is outside the product API',
        ),
      );
    }
    if (!document.supportsS256) {
      return Err(
        const DiscoveryInvalid(
          description: 'code_challenge_methods_supported lacks S256',
        ),
      );
    }
    if (!document.isIssuerParameterSupported) {
      return Err(
        const DiscoveryInvalid(
          description:
              'authorization_response_iss_parameter_supported is not true',
        ),
      );
    }
    final endpoints = <Uri?>[
      document.authorizationEndpoint,
      document.tokenEndpoint,
      document.jwksUri,
      document.authorizationChallengeEndpoint,
      document.revocationEndpoint,
      document.endSessionEndpoint,
      document.loginOptionsEndpoint,
      document.deviceLogoutEndpoint,
      document.globalLogoutEndpoint,
    ].nonNulls;
    if (!endpoints.every((endpoint) => endpoint.isSecureOrLoopback)) {
      return Err(
        const DiscoveryInvalid(description: 'an endpoint is not https'),
      );
    }
    return Ok(document);
  }
}
