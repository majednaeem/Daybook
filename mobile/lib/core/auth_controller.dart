import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'models.dart';
import 'token_store.dart';

/// needsSetup: first launch, the access key hasn't been entered yet.
/// unreachable: the server could not be reached.
enum AuthStatus { loading, needsSetup, signedIn, unreachable }

/// Single-owner mode: the app belongs to one person.
/// The access key is entered once, kept in secure storage, and used again whenever
/// the sign-in token runs out. No sign-up, no password.
class AuthController extends ChangeNotifier {
  AuthController({required this.api, required this.tokenStore});

  final ApiClient api;
  final TokenStore tokenStore;

  AuthStatus status = AuthStatus.loading;
  User? user;

  bool _serverLoaded = false;

  /// On app start: use the saved token; if it ran out, get a new one with the saved key.
  Future<void> restore() async {
    if (status != AuthStatus.loading) {
      status = AuthStatus.loading;
      notifyListeners();
    }
    if (!_serverLoaded) {
      _serverLoaded = true;
      final url = await tokenStore.readServerUrl();
      if (url != null && url.isNotEmpty) api.baseUrl = url;
    }
    try {
      final saved = await tokenStore.read();
      if (saved != null) {
        api.token = saved;
        try {
          user = await api.me();
          _set(AuthStatus.signedIn);
          return;
        } on ApiException catch (e) {
          if (e.kind != ApiErrorKind.unauthorized) rethrow;
          await tokenStore.clear(); // ran out; try the key below
          api.token = null;
        }
      }
      final key = await tokenStore.readOwnerKey();
      if (key == null) {
        _set(AuthStatus.needsSetup);
        return;
      }
      try {
        await _finish(await api.ownerLogin(key: key));
      } on ApiException catch (e) {
        if (e.kind != ApiErrorKind.unauthorized) rethrow;
        await tokenStore.clearOwnerKey(); // the key was changed on the server
        _set(AuthStatus.needsSetup);
      }
    } on ApiException {
      _set(AuthStatus.unreachable);
    }
  }

  /// First-time setup: checks the key with the server and remembers it.
  Future<void> setUp({required String key, String? name, required String language}) async {
    final result = await api.ownerLogin(key: key.trim(), name: name, language: language);
    await tokenStore.writeOwnerKey(key.trim());
    await _finish(result);
  }

  /// Saves a new server address and tries again with it.
  /// Saves a new name for the owner (shown as "Hello, Naeem").
  Future<void> rename(String name) async {
    user = await api.updateProfile(name: name);
    notifyListeners();
  }

  Future<void> changeServer(String url) async {
    api.baseUrl = url;
    await tokenStore.writeServerUrl(url);
    await tokenStore.clear(); // a token from another server is no use
    api.token = null;
    await restore();
  }

  Future<void> _finish(AuthResult result) async {
    await tokenStore.write(result.token);
    api.token = result.token;
    user = result.user;
    _set(AuthStatus.signedIn);
  }

  void _set(AuthStatus s) {
    status = s;
    notifyListeners();
  }
}
