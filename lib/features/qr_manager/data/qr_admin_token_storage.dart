import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../core/api/storage/token_storage.dart';
import '../../../core/storage/web_local_storage.dart';

class QrAdminTokenStorage implements TokenStorageBase {
  static const _secureStorage = FlutterSecureStorage();
  static const String _tokenKey = 'qr_admin_token';
  static const String _webTokenKey = 'mivafid_qr_admin_token';

  final FlutterSecureStorage? _customSecureStorage;

  const QrAdminTokenStorage([FlutterSecureStorage? secureStorage])
      : _customSecureStorage = secureStorage;

  FlutterSecureStorage get _storage => _customSecureStorage ?? _secureStorage;

  @override
  Future<void> saveToken(String token) async {
    if (kIsWeb) {
      webStorageSet(_webTokenKey, token);
      return;
    }
    try {
      await _storage.write(key: _tokenKey, value: token);
    } catch (_) {}
  }

  @override
  Future<String?> getToken() async {
    if (kIsWeb) {
      final stored = webStorageGet(_webTokenKey);
      if (stored != null && stored.isNotEmpty) return stored;
      try {
        final legacy = await _storage.read(key: _tokenKey);
        if (legacy != null && legacy.isNotEmpty) {
          webStorageSet(_webTokenKey, legacy);
          return legacy;
        }
      } catch (_) {}
      return null;
    }
    try {
      return await _storage.read(key: _tokenKey);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> deleteToken() async {
    if (kIsWeb) {
      webStorageRemove(_webTokenKey);
      try {
        await _storage.delete(key: _tokenKey);
      } catch (_) {}
      return;
    }
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {}
  }
}
