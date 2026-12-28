import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:miva_fid/core/api/providers/api_providers.dart';
import 'package:miva_fid/core/api/repositories/loyalty_card_repository.dart'
    show JoinCardResult;
import 'package:miva_fid/core/services/connectivity_service.dart';
import 'package:miva_fid/core/services/realtime_service.dart';
import 'package:miva_fid/features/client/models/loyalty_card.dart';
import 'package:miva_fid/features/client/providers/app_providers.dart';

class WalletNotifier extends StateNotifier<List<LoyaltyCard>> {
  WalletNotifier(this._ref) : super(const []) {
    // Connexion Reverb liée à la session client : ouverte dès l'auth
    // restaurée/complétée, fermée à la déconnexion. `fireImmediately` couvre
    // le cas d'une session déjà active au moment où ce notifier est créé.
    _ref.listen<AuthState>(authProvider, _onAuthChanged, fireImmediately: true);
    _realtimeSub = RealtimeService.instance.onCardUpdated.listen(applyRealtimeUpdate);
    // Rattrapage après coupure socket (app en arrière-plan) : un événement
    // manqué pendant la coupure n'est jamais rejoué par le serveur — recharge
    // tout le wallet (même principe que `RewardsNotifier`).
    _reconnectSub = RealtimeService.instance.onReconnected.listen((_) {
      loadMine().catchError((_) {});
    });

    // Reconnexion réseau : rafraîchissement transparent du wallet + reconnexion Reverb immédiate
    _ref.listen<ConnectivityStatus>(connectivityStatusProvider, (previous, next) {
      if (previous == ConnectivityStatus.offline && next == ConnectivityStatus.online) {
        if (_ref.read(authProvider).isAuthenticated) {
          RealtimeService.instance.reconnectIfNeeded();
          loadMine().catchError((_) {});
        }
      }
    });
  }

  final Ref _ref;
  StreamSubscription<Map<String, dynamic>>? _realtimeSub;
  StreamSubscription<void>? _reconnectSub;

  void _onAuthChanged(AuthState? previous, AuthState next) {
    final backendId = next.user?.backendId;
    if (next.isAuthenticated && backendId != null) {
      RealtimeService.instance.connect(
        channelName: 'loyalty.$backendId',
        apiClient: _ref.read(apiClientProvider),
      );
      // Fetch cards automatically when authenticated (e.g. after login or
      // startup). `previous == null` covers the `fireImmediately` case: the
      // notifier is often first created *after* login already happened
      // (wallet screen is the first widget to watch `walletProvider`), so
      // the initial listener call already sees an authenticated state with
      // no prior state to compare against — without this branch, that case
      // was silently skipped and the wallet stayed empty until a manual
      // pull-to-refresh.
      if (previous == null || !previous.isAuthenticated) {
        loadMine().catchError((_) {});
      }
    } else if (previous?.isAuthenticated == true && !next.isAuthenticated) {
      RealtimeService.instance.disconnect();
      state = const []; // Clear cards on logout
    }
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    _reconnectSub?.cancel();
    RealtimeService.instance.disconnect();
    super.dispose();
  }

  /// Charge immédiatement les cartes du cache local SQLite
  Future<void> loadFromCache() async {
    final cachedCards =
        await _ref.read(loyaltyCardRepositoryProvider).listFromCache();
    if (cachedCards.isNotEmpty && state.isEmpty) {
      state = cachedCards;
    }
  }

  /// Recharge le wallet depuis `GET /loyalty-cards` — appelé par
  /// `appStartupProvider` juste après restauration de la session, avant que
  /// l'écran de démarrage ne route vers le wallet. Sans ce rechargement, les
  /// cartes rejointes lors d'une session précédente n'existaient que dans cet
  /// état en mémoire et disparaissaient à chaque relance de l'app, alors
  /// qu'elles étaient bien enregistrées côté serveur.
  Future<void> loadMine() async {
    state = await _ref.read(loyaltyCardRepositoryProvider).listMine();
  }

  LoyaltyCard? byId(String id) {
    return state.where((c) => c.id == id).firstOrNull;
  }

  /// Ajoute une carte après un scan QR (onboarding).
  void joinRestaurant(LoyaltyCard card) {
    state = [card, ...state];
  }

  /// Rejoint le programme de fidélité d'un restaurant à partir de son
  /// `qr_token` (scan réel ou saisie manuelle) — crée/retrouve une vraie
  /// carte côté backend et l'ajoute au wallet.
  Future<JoinCardResult> joinByQrToken(String qrToken) async {
    final result = await _ref
        .read(loyaltyCardRepositoryProvider)
        .joinByQrToken(qrToken);
    if (state.any((c) => c.id == result.card.id)) return result;
    state = [result.card, ...state];
    return result;
  }

  void reorder(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= state.length) return;
    if (newIndex < 0 || newIndex >= state.length) return;
    if (oldIndex == newIndex) return;
    final list = List<LoyaltyCard>.from(state);
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    state = list;
  }

  void addStamp(String cardId) {
    state = [
      for (final c in state)
        if (c.id == cardId && c.mechanic == LoyaltyMechanic.stamps)
          c.copyWith(stampsCurrent: (c.stampsCurrent + 1).clamp(0, c.stampsGoal))
        else
          c,
    ];
  }

  /// Patch une carte depuis un événement Reverb (`RealtimeService.onCardUpdated`)
  /// — met à jour la progression sans recharger tout le wallet. Ignoré si la
  /// carte ne fait pas (encore) partie de l'état local (ex. reçu avant le
  /// premier `loadMine()`).
  ///
  /// Invalide aussi `cardHistoryProvider` de cette carte : le payload ne
  /// porte que l'état agrégé (solde/progression/niveau), jamais les lignes
  /// d'historique elles-mêmes — sans cette invalidation, l'onglet historique
  /// restait figé sur son premier chargement malgré une transaction confirmée
  /// par le serveur (bug corrigé ici).
  void applyRealtimeUpdate(Map<String, dynamic> payload) {
    final id = payload['id']?.toString();
    if (id == null) return;
    state = [
      for (final c in state)
        if (c.id == id) c.applyRealtimeUpdate(payload) else c,
    ];
    _ref.invalidate(cardHistoryProvider(id));
  }
}

final walletProvider = StateNotifierProvider<WalletNotifier, List<LoyaltyCard>>(
  (ref) => WalletNotifier(ref),
);

final selectedCardProvider = StateProvider<String?>((ref) => null);

/// Une ligne de `GET /loyalty-cards/{id}/history` — un tampon accordé, un
/// crédit ou un usage de cashback réellement enregistré côté serveur.
class CardHistoryEntry {
  final String type; // stamp | cashback_earn | cashback_redeem
  final double value;
  final double? montantCommandeFcfa;
  final DateTime date;

  const CardHistoryEntry({
    required this.type,
    required this.value,
    required this.date,
    this.montantCommandeFcfa,
  });

  factory CardHistoryEntry.fromApi(Map<String, dynamic> json) => CardHistoryEntry(
        type: json['type'] as String? ?? '',
        value: (json['value'] as num?)?.toDouble() ?? 0,
        montantCommandeFcfa: (json['montant_commande_fcfa'] as num?)?.toDouble(),
        date: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
            DateTime.now(),
      );
}

/// Historique réel d'une carte — remplace l'historique fabriqué de
/// `card_detail_screen.dart` (`_HistoryAccordionBar`).
final cardHistoryProvider =
    FutureProvider.family<List<CardHistoryEntry>, String>((ref, cardId) async {
  final rows = await ref.read(loyaltyCardServiceProvider).history(cardId);
  return rows.map(CardHistoryEntry.fromApi).toList();
});
