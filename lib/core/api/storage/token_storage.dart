import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../storage/web_local_storage.dart';

/// Interface commune à [TokenStorage] (client) et [MerchantTokenStorage],
/// pour que [ApiClient]/[AuthInterceptor] restent agnostiques du rôle.
abstract class TokenStorageBase {
  Future<void> saveToken(String token);
  Future<String?> getToken();
  Future<void> deleteToken();
}

class TokenStorage implements TokenStorageBase {
  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );
  static const _legacyStorage = FlutterSecureStorage();
  static const String _tokenKey = 'auth_token';
  static const String _webTokenKey = 'mivafid_auth_token';

  @override
  Future<void> saveToken(String token) async {
    if (kIsWeb) {
      webStorageSet(_webTokenKey, token);
      return;
    }
    await _secureStorage.write(key: _tokenKey, value: token);
  }

  @override
  Future<String?> getToken() async {
    if (kIsWeb) {
      final stored = webStorageGet(_webTokenKey);
      if (stored != null && stored.isNotEmpty) return stored;
      try {
        final legacy = await _legacyStorage.read(key: _tokenKey);
        if (legacy != null && legacy.isNotEmpty) {
          webStorageSet(_webTokenKey, legacy);
          return legacy;
        }
      } catch (_) {}
      return null;
    }
    try {
      final stored = await _secureStorage.read(key: _tokenKey);
      if (stored != null && stored.isNotEmpty) return stored;
    } on MissingPluginException {
      return null;
    } catch (_) {}
    try {
      final legacy = await _legacyStorage.read(key: _tokenKey);
      if (legacy != null && legacy.isNotEmpty) {
        await _secureStorage.write(key: _tokenKey, value: legacy);
        return legacy;
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<void> deleteToken() async {
    if (kIsWeb) {
      webStorageRemove(_webTokenKey);
      try {
        await _legacyStorage.delete(key: _tokenKey);
      } catch (_) {}
      return;
    }
    await Future.wait([
      _secureStorage.delete(key: _tokenKey).catchError((_) {}),
      _legacyStorage.delete(key: _tokenKey).catchError((_) {}),
    ]);
  }
}
