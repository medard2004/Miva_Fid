import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:miva_fid/core/api/providers/api_providers.dart';
import 'package:miva_fid/core/api/repositories/auth_repository.dart';
import 'package:miva_fid/core/services/connectivity_service.dart';
import 'package:miva_fid/core/services/realtime_service.dart';
import 'package:miva_fid/core/services/app_notification_service.dart';
import 'package:miva_fid/features/client/models/reward.dart';
import 'package:miva_fid/features/client/models/app_notification.dart';
import 'package:miva_fid/features/client/models/user.dart';
import 'package:miva_fid/features/client/providers/wallet_provider.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Récompenses
// ─────────────────────────────────────────────────────────────────────────────

class RewardsNotifier extends StateNotifier<List<Reward>> {
  RewardsNotifier(this._ref) : super(const []) {
    _ref.listen<AuthState>(authProvider, _onAuthChanged, fireImmediately: true);
    // Le payload Reverb (`{id, status}`) ne porte pas assez pour patcher en
    // place (titre/QR/expiration manquants côté déblocage) — recharger la
    // liste est ce qui garde l'écran "Mes récompenses" fiable sans
    // pull-to-refresh, comme le wallet le fait déjà pour la progression.
    _realtimeSub = RealtimeService.instance.onRewardUpdated.listen((payload) {
      final id = payload['id']?.toString();
      final statusStr = payload['status']?.toString();
      if (id != null &&
          statusStr != null &&
          (statusStr == 'used' || statusStr == 'canceled' || statusStr == 'cancelled') &&
          state.any((r) => r.id == id)) {
        final newStatus =
            statusStr == 'used' ? RewardStatus.used : RewardStatus.canceled;
        state = [
          for (final r in state)
            if (r.id == id)
              r.copyWith(
                status: newStatus,
                usedAt: newStatus == RewardStatus.used ? DateTime.now() : r.usedAt,
              )
            else
              r,
        ];
        return;
      }
      _loadMineWithRetry();
    });
    // Rattrapage : si le socket a été coupé (app en arrière-plan) pendant
    // qu'un déblocage se produisait côté marchand, l'événement Reverb est
    // perdu pour de bon (pas de replay serveur) — une reconnexion réussie
    // est le seul signal disponible pour se remettre à jour.
    _reconnectSub = RealtimeService.instance.onReconnected.listen((_) {
      _loadMineWithRetry();
    });

    // Reconnexion réseau : rafraîchissement transparent des récompenses
    _ref.listen<ConnectivityStatus>(connectivityStatusProvider, (previous, next) {
      if (previous == ConnectivityStatus.offline && next == ConnectivityStatus.online) {
        if (_ref.read(authProvider).isAuthenticated) {
          _loadMineWithRetry();
        }
      }
    });
  }

  final Ref _ref;
  StreamSubscription<Map<String, dynamic>>? _realtimeSub;
  StreamSubscription<void>? _reconnectSub;

  void _onAuthChanged(AuthState? previous, AuthState next) {
    if (next.isAuthenticated && (previous == null || !previous.isAuthenticated)) {
      _loadFromCache();
      _loadMineWithRetry();
    } else if (previous?.isAuthenticated == true && !next.isAuthenticated) {
      state = const [];
    }
  }

  Future<void> _loadFromCache() async {
    try {
      final cached =
          await _ref.read(loyaltyRewardRepositoryProvider).listFromCache();
      if (cached.isNotEmpty && state.isEmpty) {
        state = cached;
      }
    } catch (e) {
      debugPrint('[app_providers] Erreur load rewards from cache: $e');
    }
  }

  List<Reward> get available =>
      state.where((r) => r.status == RewardStatus.available && !r.isExpired).toList();
  List<Reward> get used => state.where((r) => r.status == RewardStatus.used).toList();

  /// Recharge depuis `GET /rewards` — appelé au login, par le
  /// pull-to-refresh de l'écran "Mes récompenses", et par le canal temps
  /// réel dès qu'une récompense change de statut côté marchand.
  Future<void> loadMine() async {
    state = await _ref.read(loyaltyRewardRepositoryProvider).listMine();
  }

  /// Comme [loadMine], mais retente plusieurs fois avant d'abandonner —
  /// utilisé pour les rechargements déclenchés par le temps réel, où avaler
  /// silencieusement un simple aléa réseau (timeout, coupure passagère)
  /// laissait auparavant une récompense fraîchement débloquée affichée
  /// comme "verrouillée" jusqu'au prochain pull-to-refresh manuel.
  Future<void> _loadMineWithRetry() async {
    const delays = [Duration(seconds: 1), Duration(seconds: 2), Duration(seconds: 5)];
    for (var attempt = 0; ; attempt++) {
      try {
        await loadMine();
        return;
      } catch (e) {
        debugPrint('[app_providers] Retry loadMine échoué (tentative $attempt): $e');
        if (attempt >= delays.length) return;
        await Future.delayed(delays[attempt]);
      }
    }
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    _reconnectSub?.cancel();
    super.dispose();
  }
}

final rewardsProvider = StateNotifierProvider<RewardsNotifier, List<Reward>>(
  (ref) => RewardsNotifier(ref),
);

// ─────────────────────────────────────────────────────────────────────────────
// Notifications
// ─────────────────────────────────────────────────────────────────────────────

/// Chargé depuis `GET /notifications` — les récompenses débloquées arrivent
/// maintenant par ce même flux serveur (voir `NotificationDispatcher::send`
/// côté backend, appelé au vrai déblocage), plus besoin de les synthétiser
/// depuis [rewardsProvider].
class NotificationsNotifier extends StateNotifier<List<AppNotification>> {
  NotificationsNotifier(this._ref) : super(const []) {
    _ref.listen<AuthState>(authProvider, _onAuthChanged, fireImmediately: true);
    _realtimeSub = RealtimeService.instance.onNotificationCreated.listen((payload) {
      _showToastForPayload(payload);
      load();
    });
  }

  final Ref _ref;
  StreamSubscription<Map<String, dynamic>>? _realtimeSub;

  static const _merchantTypes = {
    'merchant_new_client',
    'merchant_low_sms',
    'merchant_weekly_report',
  };

  static const _warningTypes = {
    'stamp_removed',
    'points_removed',
    'cashback_redeemed',
  };

  static const _campaignTypes = {
    'campaign',
    'admin_broadcast',
  };

  void _showToastForPayload(Map<String, dynamic> payload) {
    final type = payload['type'] as String? ?? '';
    if (_merchantTypes.contains(type)) return;

    final title = payload['title'] as String? ?? '';
    final body = payload['body'] as String? ?? '';
    final notificationId = payload['id']?.toString();
    final data = payload['data'] as Map<String, dynamic>? ?? {};
    final dedupId = data['notification_id']?.toString() ?? notificationId;
    var restaurantName =
        data['restaurant_name']?.toString() ?? payload['restaurant_name']?.toString();
    var restaurantLogo =
        data['restaurant_logo']?.toString() ?? payload['restaurant_logo']?.toString();

    if (restaurantLogo == null || restaurantLogo.isEmpty ||
        restaurantName == null || restaurantName.isEmpty) {
      final cardId = data['card_id']?.toString();
      final cards = _ref.read(walletProvider);
      for (final card in cards) {
        final matchById = cardId != null && cardId.isNotEmpty && card.id == cardId;
        final matchByName = restaurantName != null &&
            restaurantName.isNotEmpty &&
            card.restaurantName.toLowerCase() == restaurantName.toLowerCase();
        final matchByTitle = title.isNotEmpty &&
            card.restaurantName.isNotEmpty &&
            title.toLowerCase().contains(card.restaurantName.toLowerCase());
        if (matchById || matchByName || matchByTitle) {
          restaurantName ??= card.restaurantName;
          if (restaurantLogo == null || restaurantLogo.isEmpty) {
            restaurantLogo = card.logoUrl;
          }
          break;
        }
      }
    }

    if (AppNotificationService.hasBeenSeen(dedupId)) return;

    // Cas campagnes : toast façon vignette Instagram avec clic vers page détail
    if (_campaignTypes.contains(type)) {
      final campaignId =
          ((data['campaign_id'] ?? data['id'] ?? notificationId)?.toString() ??
              '')
              .trim();
      final imageUrl = data['image_url'] as String? ?? payload['image_url'] as String?;
      if (campaignId.isNotEmpty) {
        // Fusionner type + data pour que showCampaign puisse résoudre la
        // bonne destination (carte, récompense, avis, parrainage, promo…).
        final mergedData = <String, dynamic>{
          'type': type,
          ...data,
        };
        AppNotificationService.showCampaign(
          title: title.isEmpty ? 'Nouvelle offre' : title,
          body: body.isEmpty ? title : body,
          campaignId: campaignId,
          imageUrl: imageUrl,
          restaurantName: restaurantName,
          restaurantLogo: restaurantLogo,
          notificationId: dedupId,
          notificationData: mergedData,
        );
        return;
      }
    }

    if (body.isEmpty && title.isEmpty) return;

    final alreadyShown = AppNotificationService.markSeen(dedupId);
    if (alreadyShown) return;

    final isWarning = _warningTypes.contains(type);
    if ((restaurantName != null && restaurantName.isNotEmpty) ||
        (restaurantLogo != null && restaurantLogo.isNotEmpty)) {
      AppNotificationService.showEstablishmentNotification(
        title: title,
        body: body.isNotEmpty ? body : title,
        restaurantName: restaurantName,
        restaurantLogo: restaurantLogo,
        isWarning: isWarning,
        notificationData: {'type': type, ...data},
      );
      return;
    }

    final message = body.isNotEmpty ? body : title;
    if (isWarning) {
      AppNotificationService.showWarning(message);
    } else {
      AppNotificationService.showSuccess(message);
    }
  }

  void _onAuthChanged(AuthState? previous, AuthState next) {
    if (next.isAuthenticated && (previous == null || !previous.isAuthenticated)) {
      load();
    } else if (previous?.isAuthenticated == true && !next.isAuthenticated) {
      state = const [];
    }
  }

  Future<void> load() async {
    try {
      state = await _ref.read(notificationRepositoryProvider).list();
    } catch (e) {
      debugPrint('[app_providers] Erreur load notifications: $e');
    }
  }

  int get unreadCount => state.where((n) => !n.isRead).length;

  Future<void> markAllRead() async {
    // Mise à jour optimiste : l'interface reflète le changement immédiatement,
    // l'appel réseau suit en arrière-plan.
    state = [for (final n in state) n.copyWith(isRead: true)];
    try {
      await _ref.read(notificationRepositoryProvider).markAllRead();
    } catch (e) {
      debugPrint('[app_providers] Erreur markAllRead: $e');
      // En cas d'échec réseau, le prochain `load()` ré-alignera l'état.
    }
  }

  Future<void> markRead(String id) async {
    // Mise à jour optimiste : le point bleu disparaît au tap, sans attendre
    // la réponse serveur.
    state = [
      for (final n in state)
        if (n.id == id) n.copyWith(isRead: true) else n,
    ];
    try {
      await _ref.read(notificationRepositoryProvider).markRead(id);
    } catch (e) {
      debugPrint('[app_providers] Erreur markRead: $e');
      // En cas d'échec réseau, le prochain `load()` ré-alignera l'état.
    }
  }

  Future<void> remove(String id) async {
    final previousState = state;
    state = state.where((n) => n.id != id).toList();
    try {
      await _ref.read(notificationRepositoryProvider).delete(id);
    } catch (e) {
      debugPrint('[app_providers] Erreur remove notification: $e');
      state = previousState;
    }
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    super.dispose();
  }
}

final notificationsProvider =
    StateNotifierProvider<NotificationsNotifier, List<AppNotification>>(
  (ref) => NotificationsNotifier(ref),
);

// ─────────────────────────────────────────────────────────────────────────────
// Préférences de notification par établissement
// ─────────────────────────────────────────────────────────────────────────────

/// Activation des notifications par carte (par défaut activées).
class NotificationPrefsNotifier extends StateNotifier<Map<String, bool>> {
  NotificationPrefsNotifier() : super(const {});

  bool isEnabled(String cardId) => state[cardId] ?? true;

  void toggle(String cardId, bool enabled) {
    state = {...state, cardId: enabled};
  }
}

final notificationPrefsProvider =
    StateNotifierProvider<NotificationPrefsNotifier, Map<String, bool>>(
  (ref) => NotificationPrefsNotifier(),
);

// ─────────────────────────────────────────────────────────────────────────────
// Données en cours de saisie pendant l'inscription (flow temporaire)
// ─────────────────────────────────────────────────────────────────────────────

/// Données collectées en cours d'inscription, portées entre les écrans.
class SignupFlowData {
  final String fullName;
  final int? age;
  final String phone;
  final AuthProvider provider;
  final DateTime? birthDate;

  const SignupFlowData({
    this.fullName = '',
    this.age,
    this.phone = '',
    this.provider = AuthProvider.phone,
    this.birthDate,
  });

  SignupFlowData copyWith({
    String? fullName,
    int? age,
    String? phone,
    AuthProvider? provider,
    DateTime? birthDate,
  }) =>
      SignupFlowData(
        fullName: fullName ?? this.fullName,
        age: age ?? this.age,
        phone: phone ?? this.phone,
        provider: provider ?? this.provider,
        birthDate: birthDate ?? this.birthDate,
      );
}

class SignupFlowNotifier extends StateNotifier<SignupFlowData> {
  SignupFlowNotifier() : super(const SignupFlowData());

  void startPhoneSignup({
    required String fullName,
    required String phone,
    DateTime? birthDate,
    int? age,
  }) {
    final calculatedAge = age ??
        (birthDate != null
            ? (DateTime.now().difference(birthDate).inDays ~/ 365)
            : null);
    state = SignupFlowData(
      fullName: fullName,
      age: calculatedAge,
      phone: phone,
      birthDate: birthDate,
      provider: AuthProvider.phone,
    );
  }

  void startSocialSignup({required AuthProvider provider}) {
    state = SignupFlowData(provider: provider);
  }

  void setSocialDetails({
    required String fullName,
    required String phone,
    DateTime? birthDate,
  }) {
    state = state.copyWith(
      fullName: fullName,
      phone: phone,
      birthDate: birthDate,
    );
  }

  void reset() => state = const SignupFlowData();
}

final signupFlowProvider =
    StateNotifierProvider<SignupFlowNotifier, SignupFlowData>(
  (ref) => SignupFlowNotifier(),
);

// ─────────────────────────────────────────────────────────────────────────────
// Utilisateur / Auth
// ─────────────────────────────────────────────────────────────────────────────


class AuthState {
  final bool isAuthenticated;
  final AppUser? user;

  /// Dernière erreur remontée par l'API, brute.
  ///
  /// Volontairement non traduite ici : c'est [ErrorTranslator], côté écran,
  /// qui décide si elle s'affiche sous un champ ou dans un toast.
  final Object? lastError;

  /// Avatar choisi localement, affiché en attendant que l'upload aboutisse.
  final Uint8List? localAvatar;

  const AuthState({
    this.isAuthenticated = false,
    this.user,
    this.lastError,
    this.localAvatar,
  });

  AuthState copyWith({
    bool? isAuthenticated,
    AppUser? user,
    Object? lastError,
    bool clearError = false,
    Uint8List? localAvatar,
    bool clearLocalAvatar = false,
  }) =>
      AuthState(
        isAuthenticated: isAuthenticated ?? this.isAuthenticated,
        user: user ?? this.user,
        lastError: clearError ? null : (lastError ?? this.lastError),
        localAvatar: clearLocalAvatar ? null : (localAvatar ?? this.localAvatar),
      );
}

/// Session client, adossée à l'API Laravel via [AuthRepository].
///
/// Convention de retour : les méthodes renvoient un booléen de succès et
/// déposent l'erreur dans `state.lastError` plutôt que de la propager. Les
/// écrans lisent `lastError` et le passent à [ErrorTranslator], ce qui évite
/// un `try/catch` dans chaque formulaire. Les exceptions ne sont relancées
/// que là où l'appelant doit réagir (avatar, mise à jour de profil).
class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _authRepository;

  AuthNotifier(this._authRepository) : super(const AuthState());

  // ── Session ───────────────────────────────────────────────────────────────

  /// Installe une session déjà validée — utilisé par `appStartupProvider`
  /// après un `GET /auth/me` réussi au démarrage.
  void setAuthenticated(AppUser user) {
    state = AuthState(isAuthenticated: true, user: user);
  }

  /// Vide la session locale sans appeler l'API.
  ///
  /// Déclenché par [AuthInterceptor] sur un 401 : le token est déjà rejeté
  /// par le serveur, un `POST /auth/logout` échouerait de la même façon.
  void clearSession() {
    state = const AuthState();
  }

  // ── Connexion par téléphone ───────────────────────────────────────────────

  Future<bool> login(String phone, String password) async {
    state = state.copyWith(clearError: true);
    try {
      final user = await _authRepository.login(phone, password);
      state = AuthState(isAuthenticated: true, user: user);
      return true;
    } catch (e) {
      state = state.copyWith(lastError: e);
      return false;
    }
  }

  // ── Inscription ───────────────────────────────────────────────────────────

  /// Pré-valide l'étape 1 (nom, téléphone, date de naissance) avant d'afficher
  /// l'écran mot de passe.
  ///
  /// Le serveur y fait tourner `FraudRiskService` et l'unicité du numéro :
  /// mieux vaut échouer ici que de faire saisir un mot de passe pour rien.
  Future<bool> validateRegisterStep1(SignupFlowData flow) async {
    state = state.copyWith(clearError: true);
    try {
      await _authRepository.validateRegisterStep1({
        'first_name': flow.fullName,
        'phone': flow.phone,
        if (flow.birthDate != null) 'birthdate': _asDate(flow.birthDate!),
      });
      return true;
    } catch (e) {
      state = state.copyWith(lastError: e);
      return false;
    }
  }

  Future<bool> register(SignupFlowData flow, String password) async {
    state = state.copyWith(clearError: true);
    try {
      final user = await _authRepository.register({
        'first_name': flow.fullName,
        'phone': flow.phone,
        'password': password,
        'password_confirmation': password,
        if (flow.birthDate != null) 'birthdate': _asDate(flow.birthDate!),
      });
      state = AuthState(isAuthenticated: true, user: user);
      return true;
    } catch (e) {
      state = state.copyWith(lastError: e);
      return false;
    }
  }

  // ── Réinitialisation du mot de passe ──────────────────────────────────────

  Future<bool> forgotPassword(String identifier) async {
    state = state.copyWith(clearError: true);
    try {
      await _authRepository.forgotPassword(identifier);
      return true;
    } catch (e) {
      state = state.copyWith(lastError: e);
      return false;
    }
  }

  /// Renvoie le `reset_token` si l'OTP est bon, `null` sinon.
  Future<String?> verifyResetOtp(String identifier, String otp) async {
    state = state.copyWith(clearError: true);
    try {
      return await _authRepository.verifyResetOtp(identifier, otp);
    } catch (e) {
      state = state.copyWith(lastError: e);
      return null;
    }
  }

  Future<bool> resetPassword(
      String identifier, String token, String password) async {
    state = state.copyWith(clearError: true);
    try {
      await _authRepository.resetPassword(identifier, token, password);
      return true;
    } catch (e) {
      state = state.copyWith(lastError: e);
      return false;
    }
  }

  // ── Connexion sociale ─────────────────────────────────────────────────────

  /// Échange un `id_token` Google/Apple contre une session.
  ///
  /// `needs_profile_completion` vaut `true` quand le fournisseur n'a pas donné
  /// de numéro de téléphone : l'écran de complétion doit alors s'intercaler
  /// avant le wallet.
  Future<({bool success, bool needsProfileCompletion})> socialLogin(
    AuthProvider provider,
    String idToken, {
    String action = 'login',
    bool? termsAccepted,
    String? termsVersion,
    bool? marketingOptIn,
  }) async {
    state = state.copyWith(clearError: true);
    try {
      final providerName =
          provider == AuthProvider.google ? 'google' : 'apple';
      final response = await _authRepository.socialLogin(
        providerName,
        idToken,
        action: action,
        termsAccepted: termsAccepted,
        termsVersion: termsVersion,
        marketingOptIn: marketingOptIn,
      );

      state = AuthState(
        isAuthenticated: true,
        user: response['client'] as AppUser,
      );

      return (
        success: true,
        needsProfileCompletion:
            response['needs_profile_completion'] as bool? ?? false,
      );
    } catch (e) {
      state = state.copyWith(lastError: e);
      return (success: false, needsProfileCompletion: false);
    }
  }

  // ── Complétion du profil ──────────────────────────────────────────────────

  /// Complète le profil après une inscription par téléphone
  /// (ville, quartier, e-mail).
  Future<bool> completeProfile({
    String? city,
    String? country,
    String? neighborhood,
    String? email,
  }) async {
    if (state.user == null) return false;
    state = state.copyWith(clearError: true);
    try {
      final user = await _authRepository.updateProfile({
        if (city != null) 'city': city,
        if (country != null) 'country': country,
        if (neighborhood != null) 'neighborhood': neighborhood,
        if (email != null) 'email': email,
      });
      state = state.copyWith(user: user);
      return true;
    } catch (e) {
      state = state.copyWith(lastError: e);
      return false;
    }
  }

  /// Complète le profil après une connexion sociale
  /// (nom, téléphone, date de naissance).
  Future<bool> completeSocialProfile({
    required String fullName,
    required String phone,
    DateTime? birthDate,
    String? city,
    String? country,
    String? neighborhood,
    String? email,
  }) async {
    state = state.copyWith(clearError: true);
    try {
      // L'API stocke prénom et nom séparément : on découpe ici pour ne pas
      // laisser un ancien `last_name` (ex. issu du split Google au signup)
      // se retrouver dupliqué avec le nom complet saisi.
      final parts = fullName.trim().split(RegExp(r'\s+'));
      final user = await _authRepository.completeSocialProfile({
        'first_name': parts.first,
        'last_name': parts.skip(1).join(' '),
        'phone': phone,
        if (birthDate != null) 'birthdate': _asDate(birthDate),
        if (city != null) 'city': city,
        if (country != null) 'country': country,
        if (neighborhood != null) 'neighborhood': neighborhood,
        if (email != null) 'email': email,
      });
      state = AuthState(isAuthenticated: true, user: user);
      return true;
    } catch (e) {
      state = state.copyWith(lastError: e);
      return false;
    }
  }

  // ── Mot de passe (session ouverte) ────────────────────────────────────────

  Future<bool> verifyPassword(String currentPassword) async {
    state = state.copyWith(clearError: true);
    try {
      return await _authRepository.verifyPassword(currentPassword);
    } catch (e) {
      state = state.copyWith(lastError: e);
      return false;
    }
  }

  Future<bool> changePassword(
      String currentPassword, String newPassword) async {
    state = state.copyWith(clearError: true);
    try {
      await _authRepository.changePassword(currentPassword, newPassword);
      return true;
    } catch (e) {
      state = state.copyWith(lastError: e);
      return false;
    }
  }

  // ── Profil ────────────────────────────────────────────────────────────────

  /// Met à jour le profil, en optimiste puis en corrigeant avec la réponse
  /// serveur. En cas d'échec l'état précédent est restauré : afficher des
  /// données non persistées induirait l'utilisateur en erreur.
  Future<void> updateFullProfile({
    String? fullName,
    String? phoneNumber,
    DateTime? birthDate,
    String? email,
    String? city,
    String? country,
    String? neighborhood,
  }) async {
    if (state.user == null) return;

    final previousUser = state.user!;

    state = state.copyWith(
      user: previousUser.copyWith(
        fullName: fullName,
        phoneNumber: phoneNumber,
        birthDate: birthDate,
        email: email,
        city: city,
        country: country,
        neighborhood: neighborhood,
      ),
    );

    try {
      final data = <String, dynamic>{};

      // L'API stocke prénom et nom séparément.
      if (fullName != null) {
        final parts = fullName.trim().split(RegExp(r'\s+'));
        data['first_name'] = parts.first;
        data['last_name'] = parts.skip(1).join(' ');
      }
      if (phoneNumber != null) data['phone'] = phoneNumber;
      if (email != null) data['email'] = email;
      if (city != null) data['city'] = city;
      if (country != null) data['country'] = country;
      if (neighborhood != null) data['neighborhood'] = neighborhood;
      if (birthDate != null) data['birthdate'] = _asDate(birthDate);

      if (data.isNotEmpty) {
        state = state.copyWith(user: await _authRepository.updateProfile(data));
      }
    } catch (e) {
      state = state.copyWith(user: previousUser, lastError: e);
      rethrow;
    }
  }

  /// Affiche immédiatement l'image choisie, puis la remplace par l'URL
  /// renvoyée par le serveur une fois l'upload terminé.
  Future<void> updateAvatar(dynamic file) async {
    if (state.user == null) return;
    Uint8List? bytes;
    if (file is Uint8List) {
      bytes = file;
    } else {
      try {
        bytes = await (file as dynamic).readAsBytes() as Uint8List;
      } catch (_) {}
    }
    state = state.copyWith(localAvatar: bytes);
    try {
      final user = await _authRepository.uploadAvatar(file);
      state = state.copyWith(user: user, clearLocalAvatar: true);
    } catch (e) {
      state = state.copyWith(clearLocalAvatar: true, lastError: e);
      rethrow;
    }
  }

  Future<void> removeAvatar() async {
    if (state.user == null) return;
    state = state.copyWith(clearLocalAvatar: true);
    state = state.copyWith(user: await _authRepository.deleteAvatar());
  }

  // ── Déconnexion ───────────────────────────────────────────────────────────

  Future<void> signOut() async {
    state = state.copyWith(clearError: true);
    try {
      await _authRepository.logout();
    } catch (e) {
      debugPrint('[app_providers] Erreur logout API: $e');
      // Un échec réseau ou un token déjà invalide ne doit pas empêcher la
      // déconnexion : le token local est purgé dans tous les cas.
    } finally {
      state = const AuthState();
    }
  }

  Future<bool> deleteAccount() async {
    state = state.copyWith(clearError: true);
    try {
      await _authRepository.deleteAccount();
      state = const AuthState();
      return true;
    } catch (e) {
      state = state.copyWith(lastError: e);
      return false;
    }
  }

  void clearError() {
    if (state.lastError != null) {
      state = state.copyWith(clearError: true);
    }
  }

  /// Formate une date au format attendu par Laravel (`Y-m-d`).
  static String _asDate(DateTime date) =>
      date.toIso8601String().split('T').first;
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.watch(authRepositoryProvider));
});
