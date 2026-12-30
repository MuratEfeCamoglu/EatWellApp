import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Profile preferences share the same scope as their SQLite database.
class AccountPreferences {
  AccountPreferences(this.store, this.scope, this.accountId);

  final SharedPreferences store;
  final String scope;
  final String? accountId;

  static const _deviceKeys = {
    'theme_mode',
    'text_scale',
    'reduce_motion',
    'locale',
  };
  static const _legacyOwner = 'storage_legacy_owner_v1';
  static const legacy = 'denge';

  static String _accountScope(String id) {
    final encoded = base64Url.encode(utf8.encode(id)).replaceAll('=', '');
    return 'account_$encoded';
  }

  /// Older app versions stored all records in denge.sqlite. Bind that file
  /// once to the matching account, or keep it for offline use. A legacy file
  /// with unknown ownership stays on disk.
  static Future<String> resolve(
    SharedPreferences store, {
    required String? id,
    required String? email,
    required bool accountsAvailable,
  }) async {
    final savedEmail =
        store.getString('user_email')?.trim().toLowerCase() ?? '';
    final legacyCloud = store.containsKey('cloud_consent_version');
    var owner = store.getString(_legacyOwner);
    if (owner == null) {
      owner = legacyCloud || (accountsAvailable && savedEmail.isNotEmpty)
          ? 'unclaimed'
          : 'guest';
      // A build without accounts need not permanently classify a legacy file.
      if (!accountsAvailable && !legacyCloud) return legacy;
    }
    if (owner == 'unclaimed' &&
        id != null &&
        savedEmail.isNotEmpty &&
        savedEmail == email?.trim().toLowerCase()) {
      owner = 'account:$id';
    }
    if (store.getString(_legacyOwner) != owner &&
        !await store.setString(_legacyOwner, owner)) {
      throw StateError('Yerel hesap bilgisi kaydedilemedi.');
    }
    if (id == null) return owner == 'guest' ? legacy : 'guest';
    return owner == 'account:$id' ? legacy : _accountScope(id);
  }

  String _key(String key) {
    if (_deviceKeys.contains(key) ||
        key.startsWith('favorite_foods_v1_') ||
        key.startsWith('recent_barcodes_v1_')) {
      return key;
    }
    return scope == legacy ? key : 'scope:$scope:$key';
  }

  bool? getBool(String key) => store.getBool(_key(key));
  int? getInt(String key) => store.getInt(_key(key));
  double? getDouble(String key) => store.getDouble(_key(key));
  String? getString(String key) => store.getString(_key(key));
  List<String>? getStringList(String key) => store.getStringList(_key(key));
  Future<bool> setBool(String key, bool value) =>
      store.setBool(_key(key), value);
  Future<bool> setInt(String key, int value) => store.setInt(_key(key), value);
  Future<bool> setDouble(String key, double value) =>
      store.setDouble(_key(key), value);
  Future<bool> setString(String key, String value) =>
      store.setString(_key(key), value);
  Future<bool> setStringList(String key, List<String> value) =>
      store.setStringList(_key(key), value);
  Future<bool> remove(String key) => store.remove(_key(key));

  Future<void> clear(Iterable<String> profileKeys) async {
    final suffix = accountId ?? 'local';
    final results = await Future.wait([
      for (final key in profileKeys) remove(key),
      remove('favorite_foods_v1_$suffix'),
      remove('recent_barcodes_v1_$suffix'),
    ]);
    if (results.contains(false)) {
      throw StateError('Yerel profil ayarları silinemedi.');
    }
  }
}
