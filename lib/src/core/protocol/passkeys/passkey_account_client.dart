import 'package:loginflow_auth/src/core/error/login_flow_error.dart';
import 'package:loginflow_auth/src/core/http/login_flow_envelope.dart';
import 'package:loginflow_auth/src/core/http/login_flow_transport.dart';
import 'package:loginflow_auth/src/core/http/transport_reply.dart';
import 'package:loginflow_auth/src/core/json/json_field_reader.dart';
import 'package:loginflow_auth/src/core/protocol/passkeys/passkey_credential.dart';
import 'package:result_controller/result_controller.dart';

/// LoginFlow's authenticated passkey account-management API
/// (`/v1/user/passkeys/*`): enroll, list, rename, delete.
///
/// Unlike the OAuth/OIDC endpoints, these are not part of
/// `GET /.well-known/openid-configuration` — they are fixed account-API
/// paths, resolved from [server] the same way the server itself mounts them
/// (`CLAUDE.md` § API Documentation of `loginflow_api`), not from discovery.
class PasskeyAccountClient {
  const PasskeyAccountClient({required this.transport, required this.server});

  final LoginFlowTransport transport;

  /// Where LoginFlow answers this app: `LoginFlowConfig.server`.
  final Uri server;

  Uri get _collection =>
      server.replace(path: '${server.path}/v1/user/passkeys');

  Uri _credential(String id) =>
      _collection.replace(path: '${_collection.path}/$id');

  /// `POST /v1/user/passkeys/enroll/start`. Returns `webauthn-rs`'s
  /// `CreationChallengeResponse`, unmodified — pass it straight to
  /// `PasskeyAuthenticator.createCredential`.
  Future<Result<Map<String, Object?>, LoginFlowError>> startEnroll({
    required String bearerToken,
    required String username,
    required String displayName,
  }) async {
    final reply = await transport.postJson(
      _collection.replace(path: '${_collection.path}/enroll/start'),
      <String, Object?>{'username': username, 'display_name': displayName},
      bearerToken: bearerToken,
    );
    return reply.flatMap(
      (reply) => reply.isSuccess ? reply.envelopeObject() : Err(_error(reply)),
    );
  }

  /// `POST /v1/user/passkeys/enroll/finish`. [credential] is the raw
  /// `PublicKeyCredential` JSON from `PasskeyAuthenticator.createCredential`.
  Future<Result<PasskeyCredential, LoginFlowError>> finishEnroll({
    required String bearerToken,
    required Map<String, Object?> credential,
    String? name,
  }) async {
    final reply = await transport.postJson(
      _collection.replace(path: '${_collection.path}/enroll/finish'),
      <String, Object?>{'credential': credential, 'name': ?name},
      bearerToken: bearerToken,
    );
    return reply.flatMap(_toCredential);
  }

  /// `GET /v1/user/passkeys`.
  Future<Result<List<PasskeyCredential>, LoginFlowError>> list({
    required String bearerToken,
  }) async {
    final reply = await transport.getJson(
      _collection,
      bearerToken: bearerToken,
    );
    return reply.flatMap((reply) {
      if (!reply.isSuccess) {
        return Err(_error(reply));
      }
      return reply.envelopeList().flatMap((items) {
        try {
          return Ok(items.map(PasskeyCredential.fromJson).toList());
        } on FormatException catch (error) {
          return Err(
            ServerResponseInvalid(
              statusCode: reply.statusCode,
              description: error.message,
            ),
          );
        }
      });
    });
  }

  /// `PATCH /v1/user/passkeys/{id}`.
  Future<Result<PasskeyCredential, LoginFlowError>> rename({
    required String bearerToken,
    required String id,
    required String name,
  }) async {
    final reply = await transport.patchJson(_credential(id), <String, Object?>{
      'name': name,
    }, bearerToken: bearerToken);
    return reply.flatMap(_toCredential);
  }

  /// `DELETE /v1/user/passkeys/{id}`.
  Future<Result<void, LoginFlowError>> delete({
    required String bearerToken,
    required String id,
  }) async {
    final reply = await transport.deleteJson(
      _credential(id),
      bearerToken: bearerToken,
    );
    return reply.flatMap(
      (reply) => reply.isSuccess ? Ok(null) : Err(_error(reply)),
    );
  }

  /// A coded `403` is the server's refusal of a passkey path that cannot
  /// serve this caller ([PasskeyAccountRefused] with its code); anything
  /// else (step-up, rate limit, a missing passkey) is the account API's
  /// usual error.
  LoginFlowError _error(TransportReply reply) {
    if (reply.statusCode != 403) {
      return reply.toAccountApiError();
    }
    final code = reply.jsonObject().when(
      ok: (json) => json.optionalObject('error')?.optionalString('code'),
      err: (_) => null,
    );
    return code == null
        ? reply.toAccountApiError()
        : PasskeyAccountRefused(code: code);
  }

  Result<PasskeyCredential, LoginFlowError> _toCredential(
    TransportReply reply,
  ) {
    if (!reply.isSuccess) {
      return Err(_error(reply));
    }
    return reply.envelopeObject().flatMap((json) {
      try {
        return Ok(PasskeyCredential.fromJson(json));
      } on FormatException catch (error) {
        return Err(
          ServerResponseInvalid(
            statusCode: reply.statusCode,
            description: error.message,
          ),
        );
      }
    });
  }
}
