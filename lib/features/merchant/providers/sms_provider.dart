import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
/// Cache-First + `@riverpod` autoDispose : affiche immédiatement les données
/// en cache (évite 15-30 s d'attente réseau) et rafraîchit en arrière-plan,
/// tout en se réinitialisant proprement si l'écran est détruit.
@riverpod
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
    final cache = ref.watch(offlineCacheServiceProvider);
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
    return _mergePendingOptimistic(rows.map(CampaignModel.fromJson).toList());
  }

  List<CampaignModel> _mergePendingOptimistic(List<CampaignModel> serverRows) {
    final pending = ref.read(campaignDispatchQueueProvider).pendingCampaigns;
    if (pending.isEmpty) return serverRows;
    final serverIds = serverRows.map((c) => c.id).toSet();
    final uniquePending =
        pending.where((p) => !serverIds.contains(p.id)).toList();
    return [...uniquePending, ...serverRows];
  }

  Future<void> _refreshInBackground(int gen) async {
    try {
      final rows = await ref.read(merchantDashboardServiceProvider).campaigns();
      await ref.read(offlineCacheServiceProvider).saveMerchantCampaigns(rows);
      if (!_disposed && gen == _generation) {
        state = AsyncData(
          _mergePendingOptimistic(rows.map(CampaignModel.fromJson).toList()),
        );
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
        state = AsyncData(
          _mergePendingOptimistic(rows.map(CampaignModel.fromJson).toList()),
        );
      }
    } catch (e, st) {
      if (!hadValue && !_disposed && gen == _generation) {
        state = AsyncError(e, st);
      }
      rethrow;
    }
  }

  void upsertOptimistic(CampaignModel campaign) {
    final current = state.valueOrNull ?? const <CampaignModel>[];
    final idx = current.indexWhere((c) => c.id == campaign.id);
    final next = idx == -1
        ? [campaign, ...current]
        : [
            for (int i = 0; i < current.length; i++)
              if (i == idx) campaign else current[i],
          ];
    state = AsyncData(next);
  }

  void replaceOptimistic(String localId, CampaignModel? serverCampaign) {
    final current = state.valueOrNull;
    if (current == null) return;
    final next = <CampaignModel>[
      for (final c in current)
        if (c.id == localId)
          if (serverCampaign != null) serverCampaign else c.copyWith(status: 'sent')
        else
          c,
    ];
    state = AsyncData(next);
  }

  void removeOptimistic(String localId) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.where((c) => c.id != localId).toList());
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
    ref.invalidateSelf();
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
    ref.invalidateSelf();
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
    ref.invalidateSelf();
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
    ref.invalidateSelf();
    return result;
  }

  /// Masque une campagne de l'historique (réversible côté serveur) —
  /// optimiste : retirée de la liste locale avant confirmation serveur,
  /// remise si l'appel échoue.
  Future<void> archive(String campaignId) async {
    final previous = state;
    state = AsyncData([
      for (final c in state.valueOrNull ?? const [])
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
      for (final c in state.valueOrNull ?? const [])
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

/// Charge utile conservée en mémoire pour permettre un renvoi immédiat en cas
/// d'échec réseau lors de l'envoi en file d'attente.
class _QueuedCampaignPayload {
  const _QueuedCampaignPayload({
    required this.optimistic,
    required this.type,
    this.title,
    this.message,
    this.imageUrl,
    this.localImagePath,
    required this.recipientType,
    this.clientIds = const [],
    this.scheduledAt,
  });

  final CampaignModel optimistic;
  final String type;
  final String? title;
  final String? message;
  final String? imageUrl;
  final String? localImagePath;
  final String recipientType;
  final List<int> clientIds;
  final DateTime? scheduledAt;
}

/// Orchestrateur `keepAlive` d'envoi asynchrone de campagnes.
///
/// Survit à la fermeture du wizard ([CampaignSummaryScreen]) : insère
/// immédiatement une carte optimiste `queued` dans [SmsNotifier], exécute le
/// `POST /merchant/campaigns` en arrière-plan et réconcilie le résultat ou
/// expose un état `failed` réessayable.
class CampaignDispatchQueue {
  CampaignDispatchQueue(this._ref);

  final Ref _ref;
  final Map<String, _QueuedCampaignPayload> _pending = {};

  List<CampaignModel> get pendingCampaigns =>
      _pending.values.map((e) => e.optimistic).toList(growable: false);

  String enqueueSend({
    required String type,
    String? title,
    String? message,
    String? imageUrl,
    String? localImagePath,
    required String recipientType,
    List<int> clientIds = const [],
    required int estimatedRecipientsCount,
    DateTime? scheduledAt,
  }) {
    final localId = 'local_${DateTime.now().microsecondsSinceEpoch}';
    final merchantId =
        _ref.read(merchantAuthProvider).restaurant?.id ?? '';

    final optimistic = CampaignModel(
      id: localId,
      merchantId: merchantId,
      type: type,
      title: title ?? '',
      message: message ?? '',
      imageUrl: imageUrl,
      recipientType: recipientType,
      recipientsCount: estimatedRecipientsCount,
      status: scheduledAt != null ? 'scheduled' : 'queued',
      scheduledAt: scheduledAt,
      createdAt: DateTime.now(),
    );

    final payload = _QueuedCampaignPayload(
      optimistic: optimistic,
      type: type,
      title: title,
      message: message,
      imageUrl: imageUrl,
      localImagePath: localImagePath,
      recipientType: recipientType,
      clientIds: clientIds,
      scheduledAt: scheduledAt,
    );

    _pending[localId] = payload;
    _safeUpsert(optimistic);
    unawaited(_execute(localId, payload));
    return localId;
  }

  void retry(String localId) {
    final existing = _pending[localId];
    if (existing == null) return;
    final requeued = existing.optimistic.copyWith(
      status: existing.scheduledAt != null ? 'scheduled' : 'queued',
    );
    final nextPayload = _QueuedCampaignPayload(
      optimistic: requeued,
      type: existing.type,
      title: existing.title,
      message: existing.message,
      imageUrl: existing.imageUrl,
      localImagePath: existing.localImagePath,
      recipientType: existing.recipientType,
      clientIds: existing.clientIds,
      scheduledAt: existing.scheduledAt,
    );
    _pending[localId] = nextPayload;
    _safeUpsert(requeued);
    unawaited(_execute(localId, nextPayload));
  }

  void dismiss(String localId) {
    _pending.remove(localId);
    if (_ref.exists(smsNotifierProvider)) {
      _ref.read(smsNotifierProvider.notifier).removeOptimistic(localId);
    }
  }

  void _safeUpsert(CampaignModel campaign) {
    if (_ref.exists(smsNotifierProvider)) {
      _ref.read(smsNotifierProvider.notifier).upsertOptimistic(campaign);
    }
  }

  Future<void> _execute(String localId, _QueuedCampaignPayload payload) async {
    try {
      final raw = await _ref.read(merchantDashboardServiceProvider).sendCampaign(
            type: payload.type,
            title: payload.title,
            message: payload.message,
            imageUrl: payload.imageUrl,
            localImagePath: payload.localImagePath,
            recipientType: payload.recipientType,
            clientIds: payload.clientIds,
            scheduledAt: payload.scheduledAt,
          );
      _pending.remove(localId);
      final serverCampaign =
          raw != null ? CampaignModel.fromJson(raw) : null;
      if (_ref.exists(smsNotifierProvider)) {
        _ref
            .read(smsNotifierProvider.notifier)
            .replaceOptimistic(localId, serverCampaign);
        unawaited(
          _ref.read(smsNotifierProvider.notifier).refresh().catchError((_) {}),
        );
      }
      unawaited(_ref.read(merchantNotifierProvider.notifier).refresh());
    } catch (e) {
      debugPrint('[CampaignDispatchQueue] Échec envoi $localId: $e');
      final failed = payload.optimistic.copyWith(status: 'failed');
      _pending[localId] = _QueuedCampaignPayload(
        optimistic: failed,
        type: payload.type,
        title: payload.title,
        message: payload.message,
        imageUrl: payload.imageUrl,
        localImagePath: payload.localImagePath,
        recipientType: payload.recipientType,
        clientIds: payload.clientIds,
        scheduledAt: payload.scheduledAt,
      );
      _safeUpsert(failed);
    }
  }
}

final campaignDispatchQueueProvider = Provider<CampaignDispatchQueue>((ref) {
  return CampaignDispatchQueue(ref);
});
