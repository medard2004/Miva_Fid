import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/cache/offline_cache_database.dart';
import '../data/qr_admin_api_service.dart';

class QrAdminAuthState {
  final bool isAuthenticated;
  final bool isInitialized;
  final String? email;
  final String? errorMessage;
  final bool isLoading;

  const QrAdminAuthState({
    this.isAuthenticated = false,
    this.isInitialized = false,
    this.email,
    this.errorMessage,
    this.isLoading = false,
  });

  QrAdminAuthState copyWith({
    bool? isAuthenticated,
    bool? isInitialized,
    String? email,
    String? errorMessage,
    bool? isLoading,
    bool clearError = false,
  }) {
    return QrAdminAuthState(
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isInitialized: isInitialized ?? this.isInitialized,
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
  final QrAdminApiService _apiService;
  late final Future<void> _restoreFuture;

  QrAdminAuthNotifier({
    OfflineCacheDatabase? cacheDb,
    QrAdminApiService? apiService,
  })  : _cacheDb = cacheDb ?? OfflineCacheDatabase.instance,
        _apiService = apiService ?? QrAdminApiService(),
        super(const QrAdminAuthState()) {
    _restoreFuture = _restoreSession();
  }

  Future<void> ensureRestored() => _restoreFuture;

  Future<void> _restoreSession() async {
    try {
      final results = await Future.wait<String?>([
        _apiService.tokenStorage.getToken(),
        _apiService.tokenStorage.getSessionEmail(),
      ]);
      final token = results[0];
      final savedEmail = results[1];

      if ((token != null && token.isNotEmpty) ||
          (savedEmail != null && savedEmail.isNotEmpty)) {
        state = QrAdminAuthState(
          isAuthenticated: true,
          isInitialized: true,
          email: savedEmail ?? _expectedEmail,
        );
        return;
      }

      final saved = await _cacheDb.get(_storageKey);
      if (saved is Map<String, dynamic> && saved['authenticated'] == true) {
        final email = saved['email'] as String? ?? _expectedEmail;
        await _apiService.tokenStorage.saveSessionEmail(email);
        state = QrAdminAuthState(
          isAuthenticated: true,
          isInitialized: true,
          email: email,
        );
        return;
      }
    } catch (_) {}
    state = state.copyWith(isInitialized: true);
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);

    final cleanEmail = email.trim().toLowerCase();
    final cleanPassword = password.trim();

    // 1. Tentative d'authentification en direct sur le backend Laravel
    try {
      final res = await _apiService.login(cleanEmail, cleanPassword);
      if (res['access_token'] != null) {
        await _apiService.tokenStorage.saveSessionEmail(cleanEmail);
        try {
          await _cacheDb.put(_storageKey, {
            'authenticated': true,
            'email': cleanEmail,
            'logged_at': DateTime.now().toIso8601String(),
          });
        } catch (_) {}

        state = QrAdminAuthState(
          isAuthenticated: true,
          isInitialized: true,
          email: cleanEmail,
          isLoading: false,
        );
        return true;
      }
    } catch (_) {
      // Si le backend est temporairement indisponible (ex: offline), validation de secours
      if (cleanEmail == _expectedEmail && cleanPassword == _expectedPassword) {
        await _apiService.tokenStorage.saveSessionEmail(cleanEmail);
        try {
          await _cacheDb.put(_storageKey, {
            'authenticated': true,
            'email': cleanEmail,
            'logged_at': DateTime.now().toIso8601String(),
          });
        } catch (_) {}

        state = QrAdminAuthState(
          isAuthenticated: true,
          isInitialized: true,
          email: cleanEmail,
          isLoading: false,
        );
        return true;
      }
    }

    state = state.copyWith(
      isLoading: false,
      errorMessage: 'Identifiants invalides pour l\'espace Gestionnaire QR Codes.',
    );
    return false;
  }

  Future<void> logout() async {
    try {
      await _apiService.tokenStorage.deleteToken();
      await _cacheDb.delete(_storageKey);
    } catch (_) {}
    state = const QrAdminAuthState(isInitialized: true);
  }
}

final qrAdminAuthProvider =
    StateNotifierProvider<QrAdminAuthNotifier, QrAdminAuthState>((ref) {
  return QrAdminAuthNotifier();
});
