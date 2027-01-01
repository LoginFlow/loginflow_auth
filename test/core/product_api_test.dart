// TEST_CHARTER
// Requirement: an app configured with `LoginFlowConfig.throughApi` sends every
// request to its product's API and none to LoginFlow, for the sign-in and for
// the person's own account, without losing DPoP.
// Oracle: the origin of every request the library sent, and the `htu` of every
// proof, observed in the HTTP client.
// Risk edge: the account routes are fixed paths built from a base address, not
// from discovery: they kept going to the issuer when only discovery moved.
// Layer: core, against the fake server behind a client that behaves as the
// gateway of `loginflow_sdk`.
// Counterfactual: building any account client from `config.issuer` fails "no
// request leaves" when the issuer is known, and naming that client's path.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:loginflow_auth/loginflow_auth_core.dart';

import '../support/fake_login_flow_server.dart';
import '../support/fake_passkey_authenticator.dart';
import '../support/product_api_client.dart';
import '../support/test_clock.dart';
import '../support/test_dpop_key_store.dart';
import '../support/test_signing_keys.dart';

void main() {
  late TestSigningKeys keys;
  late FakeLoginFlowServer server;
  late ProductApiClient client;

  setUpAll(() => keys = TestSigningKeys.generate());
  setUp(() async {
    server = await FakeLoginFlowServer.start(keys)
      ..requiresDpop = true;
    client = ProductApiClient(server);
  });
  tearDown(() => server.close());

  LoginFlowAuth app({Uri? issuer, SessionStore? store}) => LoginFlowAuth(
    config: LoginFlowConfig.throughApi(
      api: ProductApiClient.address,
      issuer: issuer,
      clientId: 'app-one',
      scopes: const <String>['profile', 'email'],
      apis: const <String>[FakeLoginFlowServer.routesApi],
    ),
    httpClient: client,
    sessionStore: store ?? InMemorySessionStore(),
    pendingAuthorizationStore: InMemoryPendingAuthorizationStore(),
    passkeyAuthenticator: FakePasskeyAuthenticator(
      credentialId: 'credential-new-0001',
    ),
    dpopKeyStore: TestDpopKeyStore(),
    clock: TestClock(),
  );

  Future<void> signIn(LoginFlowAuth auth) async {
    await auth.initialize();
    final signedIn = await auth.signInWithPassword(
      loginHint: 'ana@example.com',
      password: 'correct-horse',
    );
    expect(signedIn.data, isA<SignedIn>());
  }

  for (final isIssuerKnown in <bool>[false, true]) {
    test('no request leaves for LoginFlow, and every proof is for the product '
        '(${isIssuerKnown ? 'published app' : 'new app'})', () async {
      final auth = app(issuer: isIssuerKnown ? server.issuer : null);
      await signIn(auth);

      await auth.fetchLoginOptions();
      await auth.accessTokenFor(FakeLoginFlowServer.routesApi);
      await auth.listOrganizations();
      await auth.enrollPasskey(
        username: 'ana@example.com',
        displayName: 'Ana Ruiz',
      );
      expect((await auth.listPasskeys()).errorOrNull, isNull);
      await auth.renamePasskey(id: 'credential-new-0001', name: 'Phone');
      await auth.deletePasskey('credential-new-0001');
      expect((await auth.totpStatus()).errorOrNull, isNull);
      await auth.startTotpEnrollment();
      await auth.changePassword('Another#Passw0rd2');
      await auth.pendingPhoneApprovals();
      await auth.denyPhoneSignIn('request-1');
      expect(
        (await auth.fetchProfile()).errorOrNull,
        isNull,
        reason: 'the token asked with resource=<the real issuer>',
      );
      await auth.startEmailChange('ana@new.example.com');
      await auth.listGrantableRoles(organizationId: 'org-acme');
      await auth.signOut(SignOutScope.everywhere);

      final paths = client.requests.map((request) => request.url.path).toSet();
      expect(
        paths,
        containsAll(<String>[
          '/oauth2/authorize-challenge',
          '/oauth2/token',
          '/oauth2/jwks',
          '/oauth2/login-options',
          '/oauth2/organizations',
          '/oauth2/logout-everywhere',
          '/v1/user/passkeys',
          '/v1/user/totp/status',
          '/v1/user/change-password',
          '/v1/user/device-push/pending',
          '/v1/app/profile',
          '/v1/app/email-change',
          '/v1/app/members/grantable-roles',
        ]),
      );
      for (final request in client.requests) {
        expect(
          request.url.origin,
          ProductApiClient.address.origin,
          reason: '${request.method} ${request.url}',
        );
        final proof = request.headers['DPoP'];
        if (proof != null) {
          final claims = jsonDecode(
            utf8.decode(
              base64Url.decode(base64Url.normalize(proof.split('.')[1])),
            ),
          ) as Map<String, Object?>;
          final htu = Uri.parse(claims['htu']! as String);
          expect(
            '${htu.origin}${htu.path}',
            '${request.url.origin}${request.url.path}',
          );
        }
        if (request.headers['Authorization'] case final String authorization) {
          expect(authorization, startsWith('DPoP '), reason: 'never Bearer');
        }
      }
    });
  }

  test('a document that leaves an endpoint at LoginFlow is refused', () async {
    client.leakedEndpoints = <String>{'token_endpoint'};
    final auth = app();

    final result = await auth.fetchLoginOptions();

    expect(result.errorOrNull, isA<DiscoveryInvalid>());
  });

  test('a published app refuses a document of another issuer', () async {
    final auth = app(issuer: Uri.parse('https://api.loginflow.dev'));

    final result = await auth.fetchLoginOptions();

    expect(result.errorOrNull, isA<DiscoveryInvalid>());
  });

  test(
    'the product API is an https root, never the issuer, and survives JSON',
    () {
      LoginFlowConfig config(String api, {String? issuer}) =>
          LoginFlowConfig.throughApi(
            api: Uri.parse(api),
            issuer: issuer == null ? null : Uri.parse(issuer),
            clientId: 'app-one',
          );

      for (final api in <String>[
        'http://api.acme.example',
        'https://api.acme.example/v1',
        'https://api.acme.example?x=1',
      ]) {
        expect(config(api).validate().isErr, isTrue, reason: api);
      }
      expect(
        config(
          'https://api.loginflow.dev',
          issuer: 'https://api.loginflow.dev',
        ).validate().isErr,
        isTrue,
      );
      for (final issuer in <String?>[null, 'https://api.loginflow.dev']) {
        final valid = config('https://api.acme.example', issuer: issuer);
        expect(valid.validate().isOk, isTrue);
        expect(valid.enableDpop, isTrue);
        expect(LoginFlowConfig.fromJson(valid.toJson()), valid);
        expect(valid.copyWith(clientId: 'app-one'), valid);
      }
    },
  );
}
