import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import '../core/api_client.dart';
import '../core/api_exceptions.dart';
import '../../../models/campaign_recipient_model.dart';

/// Appels HTTP du dashboard marchand (`/merchant/*`) : clientèle, validation
/// de tampons, statistiques et campagnes SMS.
///
/// Remplace les requêtes Supabase du module marchand, restées en place après
/// la migration de l'authentification vers Laravel : elles interrogeaient un
/// projet où plus aucune donnée n'était écrite.
class MerchantDashboardService {
  final ApiClient _apiClient;

  MerchantDashboardService(this._apiClient);

  Never _throwFromDio(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;

    if (status == 422 || status == 429) {
      throw ValidationException.fromResponse(data, statusCode: status);
    }
    if (status == 401) {
      throw UnauthorizedException(_backendMessage(data) ?? 'unauthorized');
    }
    if (status != null) {
      throw ServerException(
        _backendMessage(data) ?? e.message ?? 'server error',
        statusCode: status,
      );
    }
    throw NetworkException(e.message ?? 'network error', code: e.type.name);
  }

  String? _backendMessage(dynamic data) {
    if (data is Map && data['message'] != null) {
      return data['message'].toString();
    }
    return null;
  }

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      _throwFromDio(e);
    } catch (e) {
      if (e is ApiException) rethrow;
      // Une exception hors Dio (ex: décodage/format de réponse) ne doit pas
      // être masquée en NetworkException ("sans connexion internet").
      throw ServerException(e.toString(), code: 'PARSE_ERROR');
    }
  }

  Future<Map<String, dynamic>> stats() => _guard(() async {
        final response = await _apiClient.dio.get('/merchant/stats');
        return (response.data as Map).cast<String, dynamic>();
      });

  /// Page de résultats de `GET /merchant/clients`.
  ///
  /// L'API renvoie `{ data: [...cartes], meta: { current_page, last_page,
  /// per_page, total } }` — [total] alimente le compteur « X clients » de
  /// l'écran, [hasMore] pilote le scroll infini.
  Future<ClientsPage> clients({
    String? search,
    int? inactiveDays,
    String? levelKey,
    int? minCycles,
    String sort = 'activity',
    int page = 1,
    int perPage = 25,
  }) =>
      _guard(() async {
        final response = await _apiClient.dio.get(
          '/merchant/clients',
          queryParameters: {
            if (search != null && search.isNotEmpty) 'q': search,
            if (inactiveDays != null && inactiveDays > 0)
              'inactive_days': inactiveDays,
            if (levelKey != null && levelKey.isNotEmpty) 'level': levelKey,
            if (minCycles != null && minCycles > 0) 'min_cycles': minCycles,
            'sort': sort,
            'page': page,
            'per_page': perPage,
          },
        );
        final body = (response.data as Map).cast<String, dynamic>();
        final items = ((body['data'] as List?) ?? const [])
            .map((e) => (e as Map).cast<String, dynamic>())
            .toList();
        final meta =
            ((body['meta'] as Map?) ?? const {}).cast<String, dynamic>();

        return ClientsPage(
          items: items,
          total: (meta['total'] as num?)?.toInt() ?? items.length,
          currentPage: (meta['current_page'] as num?)?.toInt() ?? page,
          lastPage: (meta['last_page'] as num?)?.toInt() ?? page,
        );
      });

  /// Fiche d'une carte du commerce (`GET /merchant/clients/{card}`).
  Future<Map<String, dynamic>?> client(String cardId) async {
    try {
      final response = await _apiClient.dio.get('/merchant/clients/$cardId');
      return ((response.data as Map)['client'] as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      _throwFromDio(e);
    }
  }

  /// Historique des opérations d'une carte (`GET /merchant/clients/{card}/history`),
  /// avec attribution : `staff_name`/`staff_role` valent `null` quand
  /// l'opération a été effectuée par l'admin directement (pas par un
  /// opérateur).
  Future<HistoryPage> history(
    String cardId, {
    int page = 1,
    int perPage = 15,
  }) =>
      _guard(() async {
        final response = await _apiClient.dio.get(
          '/merchant/clients/$cardId/history',
          queryParameters: {
            'page': page,
            'per_page': perPage,
          },
        );
        final body = (response.data as Map).cast<String, dynamic>();
        final items = ((body['history'] as List?) ?? const [])
            .map((e) => (e as Map).cast<String, dynamic>())
            .toList();
        final meta =
            ((body['meta'] as Map?) ?? const {}).cast<String, dynamic>();

        return HistoryPage(
          items: items,
          total: (meta['total'] as num?)?.toInt() ?? items.length,
          currentPage: (meta['current_page'] as num?)?.toInt() ?? page,
          lastPage: (meta['last_page'] as num?)?.toInt() ?? page,
        );
      });

  /// Retourne `null` quand aucune carte du commerce ne correspond (404),
  /// l'écran de validation traitant ce cas comme « client inconnu » et non
  /// comme une erreur réseau.
  Future<Map<String, dynamic>?> lookup(String code) async {
    try {
      final response = await _apiClient.dio.get(
        '/merchant/clients/lookup',
        queryParameters: {'code': code},
      );
      return ((response.data as Map)['client'] as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      _throwFromDio(e);
    }
  }

  /// [amountFcfa] requis côté serveur en mode "Achat" (`spend`) — le montant
  /// réel de l'achat, converti en points au taux du programme.
  Future<Map<String, dynamic>> addStamp(
    String cardId, {
    double? amountFcfa,
    String? idempotencyKey,
  }) =>
      _guard(() async {
        final data = <String, dynamic>{};
        if (amountFcfa != null) data['amount_fcfa'] = amountFcfa;
        if (idempotencyKey != null) data['idempotency_key'] = idempotencyKey;
        final response = await _apiClient.dio.post(
          '/merchant/clients/$cardId/stamps',
          data: data.isNotEmpty ? data : null,
        );
        return (response.data as Map).cast<String, dynamic>();
      });

  /// Annule le dernier tampon accordé sur la carte. Le serveur refuse
  /// (422) si la récompense qu'il avait débloquée a déjà été utilisée.
  Future<Map<String, dynamic>> removeStamp(String cardId) => _guard(() async {
        final response =
            await _apiClient.dio.delete('/merchant/clients/$cardId/stamps');
        return (response.data as Map).cast<String, dynamic>();
      });

  /// Mode Cashback : utilise une partie du solde comme réduction sur
  /// l'achat en cours (`amountFcfa`), plafonnée côté serveur.
  Future<Map<String, dynamic>> redeemCashback(
    String cardId, {
    required double amountFcfa,
    required double redeemAmountFcfa,
  }) =>
      _guard(() async {
        final response = await _apiClient.dio.post(
          '/merchant/clients/$cardId/redeem-cashback',
          data: {
            'amount_fcfa': amountFcfa,
            'redeem_amount_fcfa': redeemAmountFcfa,
          },
        );
        return (response.data as Map).cast<String, dynamic>();
      });

  /// Retourne `null` quand aucune récompense du commerce ne correspond au
  /// jeton scanné (404) — même convention que [lookup].
  Future<Map<String, dynamic>?> lookupReward(String token) async {
    try {
      final response = await _apiClient.dio.get(
        '/merchant/rewards/lookup',
        queryParameters: {'token': token},
      );
      return ((response.data as Map)['reward'] as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      _throwFromDio(e);
    }
  }

  /// [token] est le jeton QR renvoyé par [lookupReward] — le serveur refuse
  /// la validation (422) sans preuve que le QR a bien été scanné.
  Future<Map<String, dynamic>> redeemReward(
    String rewardId, {
    required String token,
  }) =>
      _guard(() async {
        final response = await _apiClient.dio.post(
          '/merchant/rewards/$rewardId/redeem',
          data: {'token': token},
        );
        return (response.data as Map).cast<String, dynamic>();
      });

  Future<Map<String, dynamic>> cancelReward(String rewardId, {String? reason}) =>
      _guard(() async {
        final response = await _apiClient.dio.post(
          '/merchant/rewards/$rewardId/cancel',
          data: reason != null ? {'reason': reason} : null,
        );
        return (response.data as Map).cast<String, dynamic>();
      });

  /// Parrainages de l'établissement (`GET /merchant/referrals`) — parrain,
  /// filleul, statut, récompense attribuée.
  Future<List<Map<String, dynamic>>> referrals() => _guard(() async {
        final response = await _apiClient.dio.get('/merchant/referrals');
        return ((response.data as Map)['referrals'] as List)
            .map((e) => (e as Map).cast<String, dynamic>())
            .toList();
      });

  Future<
      ({
        List<Map<String, dynamic>> campaigns,
        int currentPage,
        int lastPage,
        bool hasMore,
        int total,
      })> campaignsPaginated({
    bool archived = false,
    int page = 1,
    int limit = 20,
  }) =>
      _guard(() async {
        final response = await _apiClient.dio.get(
          '/merchant/campaigns',
          queryParameters: {
            if (archived) 'archived': 1,
            'page': page,
            'limit': limit,
          },
        );
        final data = response.data;
        if (data is! Map || data['campaigns'] is! List) {
          throw ServerException('Réponse campagnes invalide');
        }
        final rows = (data['campaigns'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        final meta = data['meta'] is Map
            ? Map<String, dynamic>.from(data['meta'] as Map)
            : const <String, dynamic>{};
        final currentPage = (meta['current_page'] as num?)?.toInt() ?? page;
        final lastPage = (meta['last_page'] as num?)?.toInt() ?? page;
        final hasMore =
            meta['has_more'] as bool? ?? (currentPage < lastPage || rows.length >= limit);
        final total = (meta['total'] as num?)?.toInt() ?? rows.length;
        return (
          campaigns: rows,
          currentPage: currentPage,
          lastPage: lastPage,
          hasMore: hasMore,
          total: total,
        );
      });

  Future<List<Map<String, dynamic>>> campaigns({
    bool archived = false,
    int page = 1,
    int limit = 20,
  }) async {
    final res = await campaignsPaginated(
      archived: archived,
      page: page,
      limit: limit,
    );
    return res.campaigns;
  }

  /// Masque une campagne de l'historique (réversible côté serveur, pas de
  /// suppression) — `POST /merchant/campaigns/{id}/archive`.
  Future<void> archiveCampaign(String campaignId) => _guard(() async {
        await _apiClient.dio.post('/merchant/campaigns/$campaignId/archive');
      });

  /// Supprime définitivement une campagne — `DELETE /merchant/campaigns/{id}`.
  Future<void> deleteCampaign(String campaignId) => _guard(() async {
        await _apiClient.dio.delete('/merchant/campaigns/$campaignId');
      });

  /// Renvoie une notification/campagne aux échecs ou à tous — `POST /merchant/campaigns/{id}/resend`.
  Future<Map<String, dynamic>> resendCampaign(
    String campaignId, {
    required String mode,
  }) =>
      _guard(() async {
        final response = await _apiClient.dio.post(
          '/merchant/campaigns/$campaignId/resend',
          data: {'mode': mode},
        );
        return (response.data as Map).cast<String, dynamic>();
      });

  /// Détail complet d'une campagne avec la liste des destinataires et leur
  /// statut de livraison — `GET /merchant/campaigns/{id}`.
  Future<Map<String, dynamic>> campaignDetail(String campaignId) =>
      _guard(() async {
        final response =
            await _apiClient.dio.get('/merchant/campaigns/$campaignId');
        return ((response.data as Map)['campaign'] as Map)
            .cast<String, dynamic>();
      });

  Future<int> recipientCount(String recipientType) => _guard(() async {
        final response = await _apiClient.dio.get(
          '/merchant/campaigns/recipients',
          queryParameters: {'recipient_type': recipientType},
        );
        return (response.data as Map)['recipients_count'] as int? ?? 0;
      });

  /// Liste hydratée (nom/téléphone) des destinataires d'un segment, pour la
  /// page "Destinataires" du wizard de campagne (cases à cocher).
  Future<List<CampaignRecipientModel>> recipientsList({
    required String recipientType,
    String? q,
    String sort = 'activity',
  }) =>
      _guard(() async {
        final response = await _apiClient.dio.get(
          '/merchant/campaigns/recipients-list',
          queryParameters: {
            'recipient_type': recipientType,
            if (q != null && q.isNotEmpty) 'q': q,
            'sort': sort,
          },
        );
        return ((response.data as Map)['recipients'] as List)
            .map((e) =>
                CampaignRecipientModel.fromJson((e as Map).cast<String, dynamic>()))
            .toList();
      });

  Future<MultipartFile> _multipartFromPath(String localPath) async {
    final xfile = XFile(localPath);
    final bytes = await xfile.readAsBytes();
    final name = xfile.name.isNotEmpty && xfile.name.contains('.')
        ? xfile.name
        : 'campaign.jpg';
    return MultipartFile.fromBytes(bytes, filename: name);
  }

  Future<Map<String, dynamic>?> sendCampaign({
    required String type,
    String? title,
    String? message,
    String? imageUrl,
    String? localImagePath,
    required String recipientType,
    List<int> clientIds = const [],
    DateTime? scheduledAt,
  }) =>
      _guard(() async {
        final Response<dynamic> response;
        if (localImagePath != null) {
          final Map<String, dynamic> formDataMap = {
            'type': type,
            if (title != null) 'title': title,
            if (message != null) 'message': message,
            if (imageUrl != null) 'image_url': imageUrl,
            'recipient_type': recipientType,
            if (scheduledAt != null)
              'scheduled_at': scheduledAt.toUtc().toIso8601String(),
            'image': await _multipartFromPath(localImagePath),
          };
          for (int i = 0; i < clientIds.length; i++) {
            formDataMap['client_ids[$i]'] = clientIds[i];
          }
          response = await _apiClient.dio.post(
            '/merchant/campaigns',
            data: FormData.fromMap(formDataMap),
          );
        } else {
          response = await _apiClient.dio.post('/merchant/campaigns', data: {
            'type': type,
            if (title != null) 'title': title,
            if (message != null) 'message': message,
            if (imageUrl != null) 'image_url': imageUrl,
            'recipient_type': recipientType,
            if (clientIds.isNotEmpty) 'client_ids': clientIds,
            if (scheduledAt != null)
              'scheduled_at': scheduledAt.toUtc().toIso8601String(),
          });
        }
        final data = response.data;
        if (data is Map && data['campaign'] is Map) {
          return Map<String, dynamic>.from(data['campaign'] as Map);
        }
        return null;
      });

  /// Sauvegarde une campagne en brouillon — `POST /merchant/campaigns/draft`.
  Future<void> saveDraft({
    String? campaignId,
    required String type,
    String? title,
    String? message,
    String? imageUrl,
    String? localImagePath,
    String? recipientType,
    List<int>? clientIds,
    DateTime? scheduledAt,
    int draftStep = 1,
  }) =>
      _guard(() async {
        if (localImagePath != null) {
          final Map<String, dynamic> formDataMap = {
            if (campaignId != null) 'id': campaignId,
            'type': type,
            if (title != null) 'title': title,
            if (message != null) 'message': message,
            if (imageUrl != null) 'image_url': imageUrl,
            if (recipientType != null) 'recipient_type': recipientType,
            if (scheduledAt != null)
              'scheduled_at': scheduledAt.toUtc().toIso8601String(),
            'draft_step': draftStep,
            'image': await _multipartFromPath(localImagePath),
          };
          if (clientIds != null) {
            for (int i = 0; i < clientIds.length; i++) {
              formDataMap['client_ids[$i]'] = clientIds[i];
            }
          }
          await _apiClient.dio.post(
            '/merchant/campaigns/draft',
            data: FormData.fromMap(formDataMap),
          );
        } else {
          await _apiClient.dio.post('/merchant/campaigns/draft', data: {
            if (campaignId != null) 'id': campaignId,
            'type': type,
            if (title != null) 'title': title,
            if (message != null) 'message': message,
            if (imageUrl != null) 'image_url': imageUrl,
            if (recipientType != null) 'recipient_type': recipientType,
            if (clientIds != null) 'client_ids': clientIds,
            if (scheduledAt != null)
              'scheduled_at': scheduledAt.toUtc().toIso8601String(),
            'draft_step': draftStep,
          });
        }
      });

  /// Édite une campagne encore programmée ou en brouillon — `PUT /merchant/campaigns/{id}`.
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
  }) =>
      _guard(() async {
        if (localImagePath != null) {
          final Map<String, dynamic> formDataMap = {
            '_method': 'PUT', // workaround since PUT with multipart is often problematic on some servers
            'type': type,
            if (title != null) 'title': title,
            if (message != null) 'message': message,
            if (imageUrl != null) 'image_url': imageUrl,
            'recipient_type': recipientType,
            if (scheduledAt != null) 'scheduled_at': scheduledAt.toUtc().toIso8601String(),
            'image': await _multipartFromPath(localImagePath),
          };
          for (int i = 0; i < clientIds.length; i++) {
            formDataMap['client_ids[$i]'] = clientIds[i];
          }
          await _apiClient.dio.post(
            '/merchant/campaigns/$campaignId',
            data: FormData.fromMap(formDataMap),
          );
        } else {
          await _apiClient.dio.put('/merchant/campaigns/$campaignId', data: {
            'type': type,
            if (title != null) 'title': title,
            if (message != null) 'message': message,
            if (imageUrl != null) 'image_url': imageUrl,
            'recipient_type': recipientType,
            'client_ids': clientIds,
            if (scheduledAt != null) 'scheduled_at': scheduledAt.toUtc().toIso8601String(),
          });
        }
      });
}

/// Une page de la liste clients marchande (voir [MerchantDashboardService.clients]).
class ClientsPage {
  const ClientsPage({
    required this.items,
    required this.total,
    required this.currentPage,
    required this.lastPage,
  });

  final List<Map<String, dynamic>> items;
  final int total;
  final int currentPage;
  final int lastPage;

  bool get hasMore => currentPage < lastPage;
}

/// Page d'historique paginé d'une carte (voir [MerchantDashboardService.history]).
class HistoryPage {
  const HistoryPage({
    required this.items,
    required this.total,
    required this.currentPage,
    required this.lastPage,
  });

  final List<Map<String, dynamic>> items;
  final int total;
  final int currentPage;
  final int lastPage;

  bool get hasMore => currentPage < lastPage;
}
