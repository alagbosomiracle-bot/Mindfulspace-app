import 'dart:async';
import 'dart:convert';

// HTTP is pinned in the dependency graph through supabase_flutter.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/services/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late SupabaseClient client;

  setUp(() async {
    client = SupabaseClient(
      'https://synthetic.invalid',
      'synthetic-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/logout')) return http.Response('', 204);
        final body = jsonDecode(request.body) as Map;
        final id = body['email'] == 'a@example.invalid' ? 'a' : 'b';
        return _response({
          'access_token': _accessToken(id),
          'refresh_token': 'test-refresh-$id',
          'token_type': 'bearer',
          'expires_in': 3600,
          'user': _user(id),
        });
      }),
    );
    await client.auth.signInWithPassword(
      email: 'a@example.invalid',
      password: 'setup',
    );
  });

  tearDown(() => client.dispose());

  test(
    'verifies the password off-session and writes only with the original bearer',
    () async {
      final calls = <String>[];
      final originalToken = client.auth.currentSession!.accessToken;
      final auth = SupabaseAuthService(
        client: client,
        passwordTransport: () => MockClient((request) async {
          calls.add(request.url.path);
          final bearer = request.headers['Authorization'];
          if (request.url.path.endsWith('/token')) {
            expect(bearer, isNull);
            expect(jsonDecode(request.body)['password'], ' current ');
            return _response({'access_token': 'temporary', 'user': _user('a')});
          }
          if (request.url.path.endsWith('/logout')) {
            expect(bearer, 'Bearer temporary');
            return http.Response('', 204);
          }
          expect(bearer, 'Bearer $originalToken');
          if (request.method == 'GET') return http.Response('', 204);
          expect(jsonDecode(request.body), containsPair('nonce', '123456'));
          expect(
            jsonDecode(request.body),
            containsPair('password', ' new secret '),
          );
          return _response(_user('a'));
        }),
      );
      await auth.requestPasswordCode('a');
      await _change(auth);
      expect(calls, [
        '/auth/v1/reauthenticate',
        '/auth/v1/token',
        '/auth/v1/logout',
        '/auth/v1/user',
      ]);
      expect(client.auth.currentSession!.accessToken, originalToken);
    },
  );

  test(
    'wrong current password never reaches the password update endpoint',
    () async {
      final auth = SupabaseAuthService(
        client: client,
        passwordTransport: () => MockClient((request) async {
          expect(request.url.path, '/auth/v1/token');
          return _response({'error_code': 'invalid_credentials'}, status: 400);
        }),
      );
      await expectLater(
        _change(auth),
        throwsA(
          isA<AuthException>().having(
            (error) => error.code,
            'code',
            'invalid_credentials',
          ),
        ),
      );
    },
  );

  test(
    'a pending verification cannot send a password update after account switching',
    () async {
      final requested = Completer<void>();
      final verified = Completer<http.Response>();
      final auth = SupabaseAuthService(
        client: client,
        passwordTransport: () => MockClient((request) async {
          if (request.url.path.endsWith('/token')) {
            requested.complete();
            return verified.future;
          }
          expect(request.url.path, '/auth/v1/logout');
          return http.Response('', 204);
        }),
      );
      final changing = _change(auth);
      final rejected = expectLater(
        changing,
        throwsA(isA<AuthSessionMissingException>()),
      );
      await requested.future;
      await client.auth.signInWithPassword(
        email: 'b@example.invalid',
        password: 'setup',
      );
      verified.complete(
        _response({'access_token': 'temporary', 'user': _user('a')}),
      );
      await rejected;
      expect(client.auth.currentUser?.id, 'b');
    },
  );
}

Future<void> _change(SupabaseAuthService auth) => auth.changePassword(
  expectedUserId: 'a',
  currentPassword: ' current ',
  code: '123456',
  newPassword: ' new secret ',
);

String _accessToken(String id) {
  String segment(Object value) =>
      base64UrlEncode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${segment({'alg': 'HS256'})}.${segment({'sub': id, 'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000})}.c2ln';
}

Map<String, Object> _user(String id) => {
  'id': id,
  'email': '$id@example.invalid',
  'aud': 'authenticated',
  'created_at': '2026-12-01T00:00:00Z',
  'app_metadata': {},
  'user_metadata': {},
};

http.Response _response(Object data, {int status = 200}) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json'},
);
