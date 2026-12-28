import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../core/api/storage/token_storage.dart';
import '../../../core/storage/web_local_storage.dart';

class QrAdminTokenStorage implements TokenStorageBase {
  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );
  static const _legacyStorage = FlutterSecureStorage();

  static const String _tokenKey = 'qr_admin_token';
  static const String _webTokenKey = 'mivafid_qr_admin_token';
  static const String _sessionEmailKey = 'mivafid_qr_admin_email';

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
        final legacy = await _legacyStorage.read(key: _tokenKey);
        if (legacy != null && legacy.isNotEmpty) {
          webStorageSet(_webTokenKey, legacy);
          return legacy;
        }
      } catch (_) {}
      return null;
    }
    try {
      final stored = await _storage.read(key: _tokenKey);
      if (stored != null && stored.isNotEmpty) return stored;
    } on MissingPluginException {
      return null;
    } catch (_) {}
    try {
      final legacy = await _legacyStorage.read(key: _tokenKey);
      if (legacy != null && legacy.isNotEmpty) {
        await _storage.write(key: _tokenKey, value: legacy);
        return legacy;
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveSessionEmail(String email) async {
    if (kIsWeb) {
      webStorageSet(_sessionEmailKey, email);
      return;
    }
    try {
      await _storage.write(key: _sessionEmailKey, value: email);
    } catch (_) {}
  }

  Future<String?> getSessionEmail() async {
    if (kIsWeb) {
      final stored = webStorageGet(_sessionEmailKey);
      return (stored != null && stored.isNotEmpty) ? stored : null;
    }
    try {
      final stored = await _storage.read(key: _sessionEmailKey);
      return (stored != null && stored.isNotEmpty) ? stored : null;
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> deleteToken() async {
    if (kIsWeb) {
      webStorageRemove(_webTokenKey);
      webStorageRemove(_sessionEmailKey);
      try {
        await _storage.delete(key: _tokenKey);
        await _storage.delete(key: _sessionEmailKey);
      } catch (_) {}
      return;
    }
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {}
    try {
      await _legacyStorage.delete(key: _tokenKey);
    } catch (_) {}
    try {
      await _storage.delete(key: _sessionEmailKey);
    } catch (_) {}
  }
}
