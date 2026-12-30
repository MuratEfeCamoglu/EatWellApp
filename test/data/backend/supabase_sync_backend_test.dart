import 'dart:convert';

import 'package:denge/data/auth.dart';
import 'package:denge/data/backend/supabase_sync_backend.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// The requests the real backend builds, answered by a [MockClient].
void main() {
  late List<http.Request> requests;
  late SupabaseSyncBackend backend;
  (int, String)? answer;
  Object? failure;

  setUp(() async {
    requests = [];
    answer = failure = null;
    final client = sb.SupabaseClient(
      'https://example.test',
      'sb_publishable_test',
      authOptions: const sb.AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        requests.add(request);
        if (failure != null) throw failure!;
        final (status, body) = answer ??
            (
              200,
              jsonEncode([
                {'id': 'r1', 'server_updated_at': 7, 'kg': 70},
              ]),
            );
        return http.Response(
          body,
          status,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    await client.auth.setInitialSession(jsonEncode({
      'access_token': 'token-of-user-1',
      'token_type': 'bearer',
      'refresh_token': 'r',
      'expires_in': 3600,
      'user': {
        'id': 'user-1',
        'aud': 'authenticated',
        'app_metadata': <String, Object?>{},
        'user_metadata': <String, Object?>{},
        'created_at': '2026-10-08T00:00:00Z',
      },
    }));
    backend = SupabaseSyncBackend(client);
  });

  test('the first page asks for the user\'s own rows from the cursor on',
      () async {
    final rows =
        await backend.fetchRows('weight_entries', since: 5, limit: 500);
    expect(rows.single['kg'], 70);

    final request = requests.single;
    expect(request.method, 'GET');
    expect(request.url.path, '/rest/v1/weight_entries');
    expect(request.headers['Authorization'], 'Bearer token-of-user-1');
    final query = request.url.queryParameters;
    expect(query['user_id'], 'eq.user-1');
    expect(query['server_updated_at'], 'gte.5');
    expect(query['order'],
        'server_updated_at.asc.nullslast,id.asc.nullslast');
    expect(query['limit'], '500');
    expect(query.containsKey('or'), isFalse);
  });

  group('deleting the account', () {
    Matcher fails(AuthFailureCode code) => throwsA(
        isA<AuthFailure>().having((f) => f.code, 'code', code));

    test('calls the RPC with the session of that account', () async {
      answer = (204, '');
      await backend.deleteAccount('user-1');
      final request = requests.single;
      expect(request.method, 'POST');
      expect(request.url.path, '/rest/v1/rpc/delete_my_account');
      expect(request.headers['Authorization'], 'Bearer token-of-user-1');
    });

    test('never touches another account', () async {
      await expectLater(backend.deleteAccount('user-2'),
          fails(AuthFailureCode.unknown));
      expect(requests, isEmpty);
    });

    test('a refusal or a dropped connection is not a success', () async {
      answer = (403, '{"code":"42501","message":"no"}');
      await expectLater(backend.deleteAccount('user-1'),
          fails(AuthFailureCode.unknown));
      failure = http.ClientException('offline');
      await expectLater(backend.deleteAccount('user-1'),
          fails(AuthFailureCode.network));
    });
  });

  test('the next page continues right after the last row', () async {
    await backend.fetchRows('food_log_entries',
        since: 7, afterId: 'r1', limit: 2);
    final query = requests.single.url.queryParameters;
    expect(query['or'],
        '(server_updated_at.gt.7,and(server_updated_at.eq.7,id.gt.r1))');
    expect(query['user_id'], 'eq.user-1');
    expect(query.containsKey('server_updated_at'), isFalse);
  });
}
