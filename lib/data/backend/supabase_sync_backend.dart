import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../auth.dart';
import '../sync/profile_snapshot.dart';
import '../sync/row_mappers.dart';
import '../sync/sync_backend.dart';
import 'supabase_auth_service.dart' show mapAuthError;

/// [SyncBackend] on the Supabase tables from `supabase/migrations/`. Row
/// Level Security limits every query to the signed-in user's rows.
class SupabaseSyncBackend implements SyncBackend {
  SupabaseSyncBackend(this._client);

  /// Uses the client set up by `SupabaseAuthService.initialize`.
  factory SupabaseSyncBackend.forInitializedClient() =>
      SupabaseSyncBackend(sb.Supabase.instance.client);

  final sb.SupabaseClient _client;

  // Requests use the session active when constructed. A later auth event
  // must not attach another account's token, including on the water RPC.
  sb.Session get _session =>
      _client.auth.currentSession ?? (throw StateError('Not signed in'));

  @override
  Future<ProfileSnapshot?> fetchProfile() async {
    final session = _session;
    final row = await _client
        .from('profiles')
        .setHeader('Authorization', 'Bearer ${session.accessToken}')
        .select()
        .eq('user_id', session.user.id)
        .maybeSingle();
    return row == null ? null : ProfileSnapshot.fromRow(row);
  }

  @override
  Future<void> upsertProfile(ProfileSnapshot snapshot) => _guard(() async {
    final session = _session;
    await _client
        .from('profiles')
        .setHeader('Authorization', 'Bearer ${session.accessToken}')
        .upsert(snapshot.toRow(session.user.id));
  });

  @override
  Future<Map<String, int>> upsertRows(
    String table,
    List<Map<String, Object?>> rows,
  ) {
    return _guard(() async {
      final session = _session;
      final stored = await _client
          .from(table)
          .setHeader('Authorization', 'Bearer ${session.accessToken}')
          .upsert([
            for (final row in rows) {...row, 'user_id': session.user.id},
          ])
          .select('id, server_updated_at');
      return {
        for (final r in stored)
          r['id'] as String: (r['server_updated_at'] as num).toInt(),
      };
    });
  }

  @override
  Future<Map<String, Object?>> upsertWater(Map<String, Object?> row) {
    return _guard(() async {
      final session = _session;
      final stored = await _client
          .rpc('upsert_water', params: waterRpcParams(row))
          .setHeader('Authorization', 'Bearer ${session.accessToken}');
      final map = Map<String, Object?>.from(stored as Map);
      return {
        ...map,
        for (final k in [
          'created_at',
          'updated_at',
          'deleted_at',
          'server_updated_at',
          'glasses',
        ])
          k: (map[k] as num?)?.toInt(),
      };
    });
  }

  @override
  Future<List<Map<String, Object?>>> fetchRows(
    String table, {
    required int since,
    String? afterId,
    required int limit,
  }) async {
    final session = _session;
    final mine = _client
        .from(table)
        .setHeader('Authorization', 'Bearer ${session.accessToken}')
        .select()
        .eq('user_id', session.user.id);
    // Several rows may share a millisecond, so the id breaks the tie.
    final page = afterId == null
        ? mine.gte('server_updated_at', since)
        : mine.or(
            'server_updated_at.gt.$since,'
            'and(server_updated_at.eq.$since,id.gt.$afterId)',
          );
    return page
        .order('server_updated_at', ascending: true)
        .order('id', ascending: true)
        .limit(limit);
  }

  @override
  Future<void> deleteAccount(String userId) async {
    try {
      if (_session.isExpired) await _client.auth.refreshSession();
      final session = _session;
      if (session.user.id != userId) {
        throw const AuthFailure(AuthFailureCode.unknown);
      }
      await _client
          .rpc<void>('delete_my_account')
          .setHeader('Authorization', 'Bearer ${session.accessToken}');
    } catch (e) {
      throw mapAuthError(e);
    }
  }

  /// Postgres refusing the data (constraint / RLS / bad input, SQLSTATE
  /// classes 22 and 23, or 42501) is a [SyncRejected]; everything else
  /// (network, 5xx) propagates unchanged so the sync retries later.
  static Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on sb.PostgrestException catch (e) {
      final code = e.code ?? '';
      if (code.startsWith('22') || code.startsWith('23') || code == '42501') {
        throw SyncRejected('${e.code}: ${e.message}');
      }
      rethrow;
    }
  }
}
