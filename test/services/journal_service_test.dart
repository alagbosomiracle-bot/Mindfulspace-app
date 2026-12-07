import 'dart:async';
import 'dart:convert';

// The HTTP transport is already locked through supabase_flutter.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindfulspace_app/services/journal_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'a committed insert with a lost response reconciles one owned row',
    () async {
      final rows = <String, Map<String, dynamic>>{};
      var inserts = 0;
      var reads = 0;
      final client = SupabaseClient(
        'https://synthetic.invalid',
        'synthetic-public-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          if (request.url.path == '/auth/v1/token') {
            final expires = DateTime.now().add(const Duration(hours: 1));
            final claims = base64Url
                .encode(
                  utf8.encode(
                    jsonEncode({
                      'sub': 'account-a',
                      'exp': expires.millisecondsSinceEpoch ~/ 1000,
                    }),
                  ),
                )
                .replaceAll('=', '');
            return _json({
              'access_token': 'eyJhbGciOiJIUzI1NiJ9.$claims.c2ln',
              'refresh_token': 'synthetic-refresh',
              'token_type': 'bearer',
              'expires_in': 3600,
              'user': {
                'id': 'account-a',
                'aud': 'authenticated',
                'created_at': '',
              },
            });
          }

          expect(request.url.path, '/rest/v1/journal_entries');
          if (request.method == 'POST') {
            inserts++;
            final row = jsonDecode(request.body) as Map<String, dynamic>;
            expect(row['user_id'], 'account-a');
            final key = row['client_request_id'] as String;
            if (rows.containsKey(key)) {
              return _json(
                {'code': '23505', 'message': 'Duplicate request'},
                status: 409,
                request: request,
              );
            }
            rows[key] = row;
            throw TimeoutException('Synthetic response lost after commit');
          }

          reads++;
          expect(request.url.queryParameters['user_id'], 'eq.account-a');
          final key = request.url.queryParameters['client_request_id']!
              .substring(3);
          final row = rows[key]!;
          return _json([
            {'content': row['content'], 'mood': row['mood']},
          ], request: request);
        }),
      );
      addTearDown(client.dispose);
      await client.auth.signInWithPassword(
        email: 'synthetic@example.invalid',
        password: 'synthetic',
      );
      final service = JournalService(client: client, userId: 'account-a');
      final submission = JournalSubmission('Synthetic reflection', 'Happy');

      await service.addEntry(submission);
      await service.addEntry(submission);

      expect(rows, hasLength(1));
      expect(inserts, 2);
      expect(reads, 2);
    },
  );
}

http.Response _json(
  Object value, {
  int status = 200,
  http.BaseRequest? request,
}) => http.Response(
  jsonEncode(value),
  status,
  request: request,
  headers: {'content-type': 'application/json'},
);
