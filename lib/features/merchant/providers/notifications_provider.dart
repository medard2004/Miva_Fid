import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/api/providers/api_providers.dart';
import '../../../core/cache/offline_cache_service.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/services/realtime_service.dart';
import '../../client/models/app_notification.dart';
import 'merchant_auth_provider.dart';

part 'notifications_provider.g.dart';

/// Centre de notifications marchand (`/merchant/notifications`).
///
/// Cache-First + `@Riverpod(keepAlive: true)` : affiche immédiatement le cache
/// local et rafraîchit en arrière-plan pour éviter toute attente bloquante.
@Riverpod(keepAlive: true)
class MerchantNotificationsNotifier extends _$MerchantNotificationsNotifier {
  int _generation = 0;
  bool _disposed = false;

  @override
  Future<List<AppNotification>> build() async {
    _disposed = false;
    ref.onDispose(() => _disposed = true);

    final restaurantId = ref.watch(
      merchantAuthProvider.select((s) => s.restaurant?.id),
    );
    if (restaurantId == null) return [];

    // Recharge la liste dès qu'une notification est créée côté serveur
    // (`NotificationCreated`, canal `merchant.{id}`) — la cloche/l'inbox
    // marchande n'attendent plus le prochain chargement manuel de l'écran.
    final sub = RealtimeService.instance.onNotificationCreated.listen((payload) {
      final current = state.valueOrNull;
      if (current != null) {
        try {
          final newNotif = AppNotification.fromApi(payload);
          if (!current.any((n) => n.id == newNotif.id)) {
            state = AsyncData([newNotif, ...current]);
          }
        } catch (e) {
          debugPrint('[MerchantNotificationsNotifier] Erreur insertion optimiste: $e');
        }
      }
      unawaited(_refreshInBackground(++_generation));
    });
    ref.onDispose(sub.cancel);

    // Rattrapage des notifications manquées lors d'une reconnexion réseau
    final reconnectSub = RealtimeService.instance.onReconnected.listen((_) {
      unawaited(_refreshInBackground(++_generation));
    });
    ref.onDispose(reconnectSub.cancel);

    ref.listen<ConnectivityStatus>(connectivityStatusProvider, (previous, next) {
      if (previous == ConnectivityStatus.offline && next == ConnectivityStatus.online) {
        unawaited(_refreshInBackground(++_generation));
      }
    });

    final gen = ++_generation;
    final cache = ref.watch(offlineCacheServiceProvider);
    final cached = await cache.getMerchantNotifications();
    if (cached != null) {
      try {
        final list = cached.map(AppNotification.fromApi).toList();
        unawaited(_refreshInBackground(gen));
        return list;
      } catch (e) {
        debugPrint('[notifications_provider] Cache notifications invalide, repli réseau: $e');
      }
    }

    final items = await ref.read(merchantNotificationRepositoryProvider).list();
    await cache.saveMerchantNotifications(items.map((n) => n.toJson()).toList());
    return items;
  }

  Future<void> _refreshInBackground(int gen) async {
    try {
      final items = await ref.read(merchantNotificationRepositoryProvider).list();
      await ref
          .read(offlineCacheServiceProvider)
          .saveMerchantNotifications(items.map((n) => n.toJson()).toList());
      if (!_disposed && gen == _generation) {
        state = AsyncData(items);
      }
    } catch (e) {
      debugPrint('[notifications_provider] Refresh background ignoré: $e');
    }
  }

  Future<void> markRead(String id) async {
    // Mise à jour optimiste : le point bleu disparaît au tap.
    final current = state.value;
    if (current != null) {
      final updated = [
        for (final n in current)
          if (n.id == id) n.copyWith(isRead: true) else n,
      ];
      state = AsyncData(updated);
      unawaited(ref.read(offlineCacheServiceProvider).saveMerchantNotifications(
        updated.map((n) => n.toJson()).toList(),
      ));
    }
    try {
      await ref.read(merchantNotificationRepositoryProvider).markRead(id);
    } catch (e) {
      debugPrint('[notifications_provider] Erreur markRead marchand: $e');
      // Le prochain build() ré-alignera l'état si en ligne.
    }
  }

  Future<void> markAllRead() async {
    // Mise à jour optimiste.
    final current = state.value;
    if (current != null) {
      final updated = [for (final n in current) n.copyWith(isRead: true)];
      state = AsyncData(updated);
      unawaited(ref.read(offlineCacheServiceProvider).saveMerchantNotifications(
        updated.map((n) => n.toJson()).toList(),
      ));
    }
    try {
      await ref.read(merchantNotificationRepositoryProvider).markAllRead();
    } catch (e) {
      debugPrint('[notifications_provider] Erreur markAllRead marchand: $e');
      // Le prochain build() ré-alignera l'état si en ligne.
    }
  }

  Future<void> delete(String id) async {
    final current = state.valueOrNull;
    if (current != null) {
      final updated = current.where((n) => n.id != id).toList();
      state = AsyncData(updated);
      unawaited(ref.read(offlineCacheServiceProvider).saveMerchantNotifications(
        updated.map((n) => n.toJson()).toList(),
      ));
    }
    try {
      await ref.read(merchantNotificationRepositoryProvider).delete(id);
    } catch (e) {
      debugPrint('[notifications_provider] Erreur delete marchand: $e');
    }
  }

  Future<void> deleteAll() async {
    final previous = state.valueOrNull;
    state = const AsyncData([]);
    unawaited(ref.read(offlineCacheServiceProvider).saveMerchantNotifications([]));
    try {
      await ref.read(merchantNotificationRepositoryProvider).deleteAll();
    } catch (e) {
      debugPrint('[notifications_provider] Erreur deleteAll marchand: $e');
      if (previous != null) {
        state = AsyncData(previous);
      }
    }
  }
}

/// Nombre de notifications marchandes non lues — calculé réactivement
/// à partir de `merchantNotificationsNotifierProvider` pour alimenter les cloches/badges.
final merchantUnreadCountProvider = Provider<int>((ref) {
  final notifs = ref.watch(merchantNotificationsNotifierProvider).valueOrNull;
  if (notifs == null) return 0;
  return notifs.where((n) => !n.isRead).length;
});
