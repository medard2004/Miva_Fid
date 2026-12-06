import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/api/providers/api_providers.dart';
import '../../../core/cache/offline_cache_service.dart';
import '../../../models/campaign_model.dart';
import '../../../models/campaign_recipient_model.dart';
import 'merchant_auth_provider.dart';
import 'merchant_provider.dart';

part 'sms_provider.g.dart';

/// Campagnes du commerce (`/merchant/campaigns`).
///
/// Approche Cache-First + KeepAlive : affiche immédiatement le cache local et
/// rafraîchit en arrière-plan pour éviter tout spinner lors des retours d'écran.
@Riverpod(keepAlive: true)
class SmsNotifier extends _$SmsNotifier {
  int _generation = 0;
  bool _disposed = false;

  @override
  Future<List<CampaignModel>> build() async {
    _disposed = false;
    ref.onDispose(() => _disposed = true);

    final restaurantId = ref.watch(
      merchantAuthProvider.select((s) => s.restaurant?.id),
    );
    if (restaurantId == null) return [];

    final gen = ++_generation;
    final cache = ref.read(offlineCacheServiceProvider);
    final cached = await cache.getMerchantCampaigns();
    if (cached != null) {
      try {
        final list = cached.map(CampaignModel.fromJson).toList();
        unawaited(_refreshInBackground(gen));
        return list;
      } catch (e) {
        debugPrint('[sms_provider] Cache campagnes invalide, repli réseau: $e');
      }
    }

    final rows = await ref.read(merchantDashboardServiceProvider).campaigns();
    await cache.saveMerchantCampaigns(rows);
    return rows.map(CampaignModel.fromJson).toList();
  }

  Future<void> _refreshInBackground(int gen) async {
    try {
      final rows = await ref.read(merchantDashboardServiceProvider).campaigns();
      await ref.read(offlineCacheServiceProvider).saveMerchantCampaigns(rows);
      if (!_disposed && gen == _generation) {
        state = AsyncData(rows.map(CampaignModel.fromJson).toList());
      }
    } catch (e) {
      debugPrint('[sms_provider] Refresh background campagnes ignoré: $e');
    }
  }

  Future<void> refresh() async {
    final gen = ++_generation;
    final hadValue = state.hasValue;
    if (!hadValue) {
      state = const AsyncLoading();
    }
    try {
      final rows = await ref.read(merchantDashboardServiceProvider).campaigns();
      await ref.read(offlineCacheServiceProvider).saveMerchantCampaigns(rows);
      if (!_disposed && gen == _generation) {
        state = AsyncData(rows.map(CampaignModel.fromJson).toList());
      }
    } catch (e, st) {
      if (!hadValue && !_disposed && gen == _generation) {
        state = AsyncError(e, st);
      }
      rethrow;
    }
  }


  /// Nombre de destinataires pour un ciblage donné — calculé par le serveur,
  /// jamais estimé côté app.
  Future<int> countRecipients(String recipientType) {
    return ref
        .read(merchantDashboardServiceProvider)
        .recipientCount(recipientType);
  }

  /// Liste hydratée des destinataires d'un segment, pour la page
  /// "Destinataires" du wizard (recherche + tri + cases à cocher).
  Future<List<CampaignRecipientModel>> fetchRecipients({
    required String recipientType,
    String? q,
    String sort = 'activity',
  }) {
    return ref.read(merchantDashboardServiceProvider).recipientsList(
          recipientType: recipientType,
          q: q,
          sort: sort,
        );
  }

  Future<void> sendCampaign({
    required String type,
    String? title,
    String? message,
    String? imageUrl,
    String? localImagePath,
    required String recipientType,
    required List<int> clientIds,
    DateTime? scheduledAt,
  }) async {
    await ref.read(merchantDashboardServiceProvider).sendCampaign(
          type: type,
          title: title,
          message: message,
          imageUrl: imageUrl,
          localImagePath: localImagePath,
          recipientType: recipientType,
          clientIds: clientIds,
          scheduledAt: scheduledAt,
        );
    // L'envoi débite le crédit SMS : rafraîchissement en arrière-plan pour ne
    // pas bloquer la redirection vers la liste des campagnes.
    unawaited(ref.read(merchantNotifierProvider.notifier).refresh());
    unawaited(_refreshInBackground(++_generation));
  }

  Future<void> saveDraft({
    String? campaignId,
    required String type,
    String? title,
    String? message,
    String? imageUrl,
    String? localImagePath,
    String? recipientType,
    List<int> clientIds = const [],
    DateTime? scheduledAt,
    int draftStep = 1,
  }) async {
    final auth = ref.read(merchantAuthProvider);
    if (!auth.isAuthenticated) throw Exception('Non authentifié');

    await ref.read(merchantDashboardServiceProvider).saveDraft(
          campaignId: campaignId,
          type: type,
          title: title,
          message: message,
          imageUrl: imageUrl,
          localImagePath: localImagePath,
          recipientType: recipientType,
          clientIds: clientIds,
          scheduledAt: scheduledAt,
          draftStep: draftStep,
        );
    unawaited(_refreshInBackground(++_generation));
  }

  /// Édite une campagne encore programmée ou en brouillon (message/destinataires/date).
  Future<void> updateCampaign({
    required String campaignId,
    required String type,
    String? title,
    String? message,
    String? imageUrl,
    String? localImagePath,
    required String recipientType,
    required List<int> clientIds,
    DateTime? scheduledAt,
  }) async {
    await ref.read(merchantDashboardServiceProvider).updateCampaign(
          campaignId: campaignId,
          type: type,
          title: title,
          message: message,
          imageUrl: imageUrl,
          localImagePath: localImagePath,
          recipientType: recipientType,
          clientIds: clientIds,
          scheduledAt: scheduledAt,
        );
    unawaited(_refreshInBackground(++_generation));
  }

  /// Renvoie une notification/campagne ('all' ou 'failed_only').
  Future<Map<String, dynamic>> resendCampaign(
    String campaignId, {
    required String mode,
  }) async {
    final result = await ref
        .read(merchantDashboardServiceProvider)
        .resendCampaign(campaignId, mode: mode);
    unawaited(ref.read(merchantNotifierProvider.notifier).refresh());
    unawaited(_refreshInBackground(++_generation));
    return result;
  }

  /// Masque une campagne de l'historique (réversible côté serveur) —
  /// optimiste : retirée de la liste locale avant confirmation serveur,
  /// remise si l'appel échoue.
  Future<void> archive(String campaignId) async {
    final previous = state;
    state = AsyncData([
      for (final c in state.value ?? const [])
        if (c.id != campaignId) c,
    ]);
    try {
      await ref.read(merchantDashboardServiceProvider).archiveCampaign(campaignId);
    } catch (e) {
      state = previous;
      rethrow;
    }
  }

  /// Supprime définitivement une campagne.
  Future<void> deleteCampaign(String campaignId) async {
    final previous = state;
    state = AsyncData([
      for (final c in state.value ?? const [])
        if (c.id != campaignId) c,
    ]);
    try {
      await ref.read(merchantDashboardServiceProvider).deleteCampaign(campaignId);
      ref.invalidate(archivedCampaignsProvider);
    } catch (e) {
      state = previous;
      rethrow;
    }
  }
}

@riverpod
Future<List<CampaignModel>> archivedCampaigns(ArchivedCampaignsRef ref) async {
  final restaurantId =
      ref.watch(merchantAuthProvider.select((s) => s.restaurant?.id));
  if (restaurantId == null) return [];
  final rows = await ref.read(merchantDashboardServiceProvider).campaigns(archived: true);
  return rows.map(CampaignModel.fromJson).toList();
}
