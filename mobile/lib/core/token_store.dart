import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// What the app remembers between launches: the sign-in token and the server address.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();

  Future<String?> readServerUrl();
  Future<void> writeServerUrl(String url);

  /// The owner access key, entered once on first launch.
  Future<String?> readOwnerKey();
  Future<void> writeOwnerKey(String key);
  Future<void> clearOwnerKey();
}

/// Stores the token encrypted with the Android Keystore.
class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'access_token';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);

  @override
  Future<void> clear() => _storage.delete(key: _key);

  static const _serverKey = 'server_url';

  @override
  Future<String?> readServerUrl() => _storage.read(key: _serverKey);

  @override
  Future<void> writeServerUrl(String url) => _storage.write(key: _serverKey, value: url);

  static const _ownerKey = 'owner_key';

  @override
  Future<String?> readOwnerKey() => _storage.read(key: _ownerKey);

  @override
  Future<void> writeOwnerKey(String key) => _storage.write(key: _ownerKey, value: key);

  @override
  Future<void> clearOwnerKey() => _storage.delete(key: _ownerKey);
}

/// Keeps the token in memory only. Used in tests.
class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this._token, this.ownerKey]);

  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;

  String? serverUrl;

  @override
  Future<String?> readServerUrl() async => serverUrl;

  @override
  Future<void> writeServerUrl(String url) async => serverUrl = url;

  String? ownerKey;

  @override
  Future<String?> readOwnerKey() async => ownerKey;

  @override
  Future<void> writeOwnerKey(String key) async => ownerKey = key;

  @override
  Future<void> clearOwnerKey() async => ownerKey = null;
}
