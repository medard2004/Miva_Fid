import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/cache/offline_cache_database.dart';

class QrAdminAuthState {
  final bool isAuthenticated;
  final String? email;
  final String? errorMessage;
  final bool isLoading;

  const QrAdminAuthState({
    this.isAuthenticated = false,
    this.email,
    this.errorMessage,
    this.isLoading = false,
  });

  QrAdminAuthState copyWith({
    bool? isAuthenticated,
    String? email,
    String? errorMessage,
    bool? isLoading,
    bool clearError = false,
  }) {
    return QrAdminAuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      email: email ?? this.email,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class QrAdminAuthNotifier extends StateNotifier<QrAdminAuthState> {
  static const String _storageKey = 'qr_admin_session';
  static const String _expectedEmail = 'qrcodeadmin@gmail.com';
  static const String _expectedPassword = 'Othnelio@0812';

  final OfflineCacheDatabase _cacheDb;

  QrAdminAuthNotifier({OfflineCacheDatabase? cacheDb})
      : _cacheDb = cacheDb ?? OfflineCacheDatabase.instance,
        super(const QrAdminAuthState()) {
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final saved = await _cacheDb.get(_storageKey);
      if (saved is Map<String, dynamic> && saved['authenticated'] == true) {
        state = QrAdminAuthState(
          isAuthenticated: true,
          email: saved['email'] as String? ?? _expectedEmail,
        );
      }
    } catch (_) {}
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);

    final cleanEmail = email.trim().toLowerCase();
    final cleanPassword = password.trim();

    if (cleanEmail == _expectedEmail && cleanPassword == _expectedPassword) {
      try {
        await _cacheDb.put(_storageKey, {
          'authenticated': true,
          'email': cleanEmail,
          'logged_at': DateTime.now().toIso8601String(),
        });
      } catch (_) {}
      state = QrAdminAuthState(
        isAuthenticated: true,
        email: cleanEmail,
        isLoading: false,
      );
      return true;
    } else {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Identifiants invalides pour l\'espace Gestionnaire QR Codes.',
      );
      return false;
    }
  }

  Future<void> logout() async {
    try {
      await _cacheDb.delete(_storageKey);
    } catch (_) {}
    state = const QrAdminAuthState();
  }
}

final qrAdminAuthProvider =
    StateNotifierProvider<QrAdminAuthNotifier, QrAdminAuthState>((ref) {
  return QrAdminAuthNotifier();
});
