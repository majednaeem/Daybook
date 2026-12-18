import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'models.dart';
import 'token_store.dart';

/// `unreachable` means a token is saved but the server could not be reached.
enum AuthStatus { loading, signedOut, signedIn, unreachable }

/// Keeps track of who is signed in and remembers them between launches.
class AuthController extends ChangeNotifier {
  AuthController({required this.api, required this.tokenStore});

  final ApiClient api;
  final TokenStore tokenStore;

  AuthStatus status = AuthStatus.loading;
  User? user;

  bool _serverLoaded = false;

  /// On app start: if a saved token still works, go straight in.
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
    final saved = await tokenStore.read();
    if (saved == null) {
      _setSignedOut();
      return;
    }
    api.token = saved;
    try {
      user = await api.me();
      status = AuthStatus.signedIn;
      notifyListeners();
    } on ApiException catch (e) {
      if (e.kind == ApiErrorKind.unauthorized) {
        await tokenStore.clear(); // expired or revoked
        api.token = null;
        _setSignedOut();
      } else {
        status = AuthStatus.unreachable; // keep the token and let the user retry
        notifyListeners();
      }
    }
  }

  /// Saves a new server address and tries again with it.
  Future<void> changeServer(String url) async {
    api.baseUrl = url;
    await tokenStore.writeServerUrl(url);
    await restore();
  }

  Future<void> signIn({required String email, required String password}) async {
    await _finish(await api.login(email: email.trim(), password: password));
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
    required String language,
  }) async {
    await _finish(await api.register(
        name: name.trim(), email: email.trim(), password: password, language: language));
  }

  Future<void> signOut() async {
    await tokenStore.clear();
    api.token = null;
    user = null;
    _setSignedOut();
  }

  Future<void> _finish(AuthResult result) async {
    await tokenStore.write(result.token);
    api.token = result.token;
    user = result.user;
    status = AuthStatus.signedIn;
    notifyListeners();
  }

  void _setSignedOut() {
    status = AuthStatus.signedOut;
    notifyListeners();
  }
}
