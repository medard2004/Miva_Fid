import 'dart:math';
import 'package:flutter/foundation.dart';
import '../../../core/cache/offline_cache_database.dart';
import '../models/managed_qr_code.dart';
import 'qr_admin_api_service.dart';

/// Repository pour gérer la persistance, la recherche et l'activation des QR codes physiques.
/// Connecté en direct à l'API Laravel avec résilience offline via SQLite / localStorage.
class QrManagerRepository {
  static const String _storageKey = 'mivafid_managed_qr_codes';

  final OfflineCacheDatabase _cacheDb;
  final QrAdminApiService _apiService;

  QrManagerRepository({
    OfflineCacheDatabase? cacheDb,
    QrAdminApiService? apiService,
  })  : _cacheDb = cacheDb ?? OfflineCacheDatabase.instance,
        _apiService = apiService ?? QrAdminApiService();

  // Alphabet lisible sans caractères ambigus (pas de 0, O, 1, I)
  static const String _codeAlphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';

  /// Génère un code court unique préfixé par "MVF-" (ex: "MVF-7X9K").
  static String generateShortCode({int length = 4, Random? random}) {
    final rng = random ?? Random.secure();
    final buffer = StringBuffer('MVF-');
    for (int i = 0; i < length; i++) {
      buffer.write(_codeAlphabet[rng.nextInt(_codeAlphabet.length)]);
    }
    return buffer.toString();
  }

  /// Récupère l'intégralité des QR codes gérés depuis le backend Laravel (avec fallback cache local).
  Future<List<ManagedQrCode>> getAllQrCodes({String? status, String? search}) async {
    try {
      final response = await _apiService.getCodes(status: status, search: search);
      final rawList = response['data'] as List?;
      if (rawList != null) {
        final items = rawList
            .whereType<Map<String, dynamic>>()
            .map((item) => ManagedQrCode.fromJson(item))
            .toList();

        // Met à jour le cache local avec les données fraîches du serveur
        await _saveAll(items);
        return items;
      }
    } catch (e) {
      debugPrint('[QrManagerRepository] Backend non disponible, utilisation du cache local: $e');
    }

    // Fallback local en cas de coupure réseau
    try {
      final decoded = await _cacheDb.get(_storageKey);
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map((item) => ManagedQrCode.fromJson(item))
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      }
      return [];
    } catch (e) {
      debugPrint('[QrManagerRepository] Erreur lecture cache local: $e');
      return [];
    }
  }

  /// Sauvegarde la liste complète des QR codes en local.
  Future<void> _saveAll(List<ManagedQrCode> list) async {
    final rawList = list.map((e) => e.toJson()).toList();
    await _cacheDb.put(_storageKey, rawList);
  }

  /// Recherche un QR code par son code court ou son URL (Backend en priorité, puis cache local).
  Future<ManagedQrCode?> findByCode(String codeOrUrl, {bool trackScan = false}) async {
    final clean = _normalizeCode(codeOrUrl);

    try {
      final res = await _apiService.resolve(clean, track: trackScan);
      final data = res['data'] as Map<String, dynamic>?;
      if (data != null) {
        return ManagedQrCode.fromJson(data);
      }
    } catch (_) {}

    // Recherche locale de secours
    final all = await getAllQrCodes();
    for (final item in all) {
      if (_normalizeCode(item.code) == clean || item.id == clean) {
        return item;
      }
    }
    return null;
  }

  /// Normalise un code pour comparaison insensible à la casse et sans tirets optionnels.
  static String _normalizeCode(String raw) {
    var s = raw.trim().toUpperCase();
    if (s.contains('/Q/')) {
      s = s.split('/Q/').last.split('?').first;
    }
    if (!s.startsWith('MVF-')) {
      s = 'MVF-$s';
    }
    return s;
  }

  /// Génère un lot de N QR codes physiques vierges (Enregistrés en base de données Laravel).
  Future<List<ManagedQrCode>> generateBatch({
    required int count,
    required String batchId,
    String? defaultNotes,
  }) async {
    if (count <= 0) return [];

    try {
      final response = await _apiService.generateBatch(
        count: count,
        batchId: batchId,
        notes: defaultNotes,
      );
      final rawList = response['data'] as List?;
      if (rawList != null) {
        final newItems = rawList
            .whereType<Map<String, dynamic>>()
            .map((item) => ManagedQrCode.fromJson(item))
            .toList();

        // Actualise le cache local
        final current = await getAllQrCodes();
        await _saveAll([...newItems, ...current]);
        return newItems;
      }
    } catch (e) {
      debugPrint('[QrManagerRepository] Erreur génération batch backend: $e');
    }

    // Fallback de génération locale si le backend est injoignable
    final current = await getAllQrCodes();
    final existingCodes = current.map((e) => e.code.toUpperCase()).toSet();
    final rng = Random.secure();

    final newItems = <ManagedQrCode>[];
    final now = DateTime.now();

    for (int i = 0; i < count; i++) {
      String code;
      do {
        code = generateShortCode(length: 4, random: rng);
      } while (existingCodes.contains(code));

      existingCodes.add(code);

      final qr = ManagedQrCode(
        id: 'qr_${now.millisecondsSinceEpoch}_$i',
        code: code,
        batchId: batchId.trim().toUpperCase(),
        status: QrCodeStatus.unassigned,
        notes: defaultNotes,
        createdAt: now,
      );

      newItems.add(qr);
    }

    final updated = [...newItems, ...current];
    await _saveAll(updated);
    return newItems;
  }

  /// Associe une URL de destination à un QR code (Enregistrement en direct dans PostgreSQL via Laravel).
  Future<ManagedQrCode> assignTargetUrl({
    required String codeOrId,
    required String targetUrl,
    String? merchantId,
    String? merchantName,
    String? locationLabel,
    String? notes,
    required String staffId,
    String? staffName,
  }) async {
    final clean = _normalizeCode(codeOrId);
    final formattedUrl = _formatUrl(targetUrl);

    try {
      final res = await _apiService.assign(
        code: clean,
        targetUrl: formattedUrl,
        merchantName: merchantName,
        locationLabel: locationLabel,
        notes: notes,
        restaurantId: merchantId != null ? int.tryParse(merchantId) : null,
      );
      final data = res['data'] as Map<String, dynamic>?;
      if (data != null) {
        final serverQr = ManagedQrCode.fromJson(data);
        return serverQr;
      }
    } catch (e) {
      debugPrint('[QrManagerRepository] Erreur association backend: $e');
    }

    // Fallback local
    final all = await getAllQrCodes();
    final index = all.indexWhere(
      (e) => _normalizeCode(e.code) == clean || e.id == clean,
    );

    final now = DateTime.now();

    if (index == -1) {
      final newQr = ManagedQrCode(
        id: 'qr_${now.millisecondsSinceEpoch}',
        code: clean,
        batchId: 'TERRAIN-${now.year}',
        status: QrCodeStatus.assigned,
        targetUrl: formattedUrl,
        merchantId: merchantId,
        merchantName: merchantName,
        locationLabel: locationLabel,
        notes: notes,
        createdAt: now,
        configuredAt: now,
        configuredByStaffId: staffId,
        configuredByStaffName: staffName,
      );
      all.insert(0, newQr);
      await _saveAll(all);
      return newQr;
    }

    final existing = all[index];
    final updated = existing.copyWith(
      status: QrCodeStatus.assigned,
      targetUrl: formattedUrl,
      merchantId: merchantId ?? existing.merchantId,
      merchantName: merchantName ?? existing.merchantName,
      locationLabel: locationLabel ?? existing.locationLabel,
      notes: notes ?? existing.notes,
      configuredAt: now,
      configuredByStaffId: staffId,
      configuredByStaffName: staffName ?? existing.configuredByStaffName,
    );

    all[index] = updated;
    await _saveAll(all);
    return updated;
  }

  /// Révoque ou désactive un QR code.
  Future<ManagedQrCode?> revokeQrCode(String codeOrId) async {
    final clean = _normalizeCode(codeOrId);
    try {
      await _apiService.updateStatus(clean, 'revoked');
    } catch (_) {}

    final all = await getAllQrCodes();
    final index = all.indexWhere(
      (e) => _normalizeCode(e.code) == clean || e.id == clean,
    );
    if (index == -1) return null;

    final updated = all[index].copyWith(status: QrCodeStatus.revoked);
    all[index] = updated;
    await _saveAll(all);
    return updated;
  }

  /// Réactive un QR code révoqué.
  Future<ManagedQrCode?> reactivateQrCode(String codeOrId) async {
    final clean = _normalizeCode(codeOrId);
    try {
      await _apiService.updateStatus(clean, 'assigned');
    } catch (_) {}

    final all = await getAllQrCodes();
    final index = all.indexWhere(
      (e) => _normalizeCode(e.code) == clean || e.id == clean,
    );
    if (index == -1) return null;

    final updated = all[index].copyWith(
      status: (all[index].targetUrl?.isNotEmpty ?? false)
          ? QrCodeStatus.assigned
          : QrCodeStatus.unassigned,
    );
    all[index] = updated;
    await _saveAll(all);
    return updated;
  }

  /// Supprime un QR code de la gestion locale.
  Future<bool> deleteQrCode(String codeOrId) async {
    final all = await getAllQrCodes();
    final clean = _normalizeCode(codeOrId);
    final index = all.indexWhere(
      (e) => _normalizeCode(e.code) == clean || e.id == clean,
    );
    if (index == -1) return false;
    all.removeAt(index);
    await _saveAll(all);
    return true;
  }

  /// Incrémente le compteur de scans lors d'une redirection locale.
  Future<ManagedQrCode?> recordScan(String codeOrId) async {
    final all = await getAllQrCodes();
    final clean = _normalizeCode(codeOrId);
    final index = all.indexWhere(
      (e) => _normalizeCode(e.code) == clean || e.id == clean,
    );

    if (index == -1) return null;

    final existing = all[index];
    final updated = existing.copyWith(
      scanCount: existing.scanCount + 1,
      lastScannedAt: DateTime.now(),
    );
    all[index] = updated;
    await _saveAll(all);
    return updated;
  }

  static String _formatUrl(String raw) {
    var trimmed = raw.trim();
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }
    return trimmed;
  }
}
