import 'dart:math';
import 'package:flutter/foundation.dart';
import '../../../core/cache/offline_cache_database.dart';
import '../models/managed_qr_code.dart';

/// Repository pour gérer la persistance, la recherche et l'activation des QR codes physiques.
class QrManagerRepository {
  static const String _storageKey = 'mivafid_managed_qr_codes';

  final OfflineCacheDatabase _cacheDb;

  QrManagerRepository({OfflineCacheDatabase? cacheDb})
      : _cacheDb = cacheDb ?? OfflineCacheDatabase.instance;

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

  /// Récupère l'intégralité des QR codes gérés.
  Future<List<ManagedQrCode>> getAllQrCodes() async {
    try {
      final decoded = await _cacheDb.get(_storageKey);
      if (decoded == null) {
        return [];
      }
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map((item) => ManagedQrCode.fromJson(item))
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      }
      return [];
    } catch (e) {
      debugPrint('[QrManagerRepository] Erreur lecture: $e');
      return [];
    }
  }

  /// Sauvegarde la liste complète des QR codes.
  Future<void> _saveAll(List<ManagedQrCode> list) async {
    final rawList = list.map((e) => e.toJson()).toList();
    await _cacheDb.put(_storageKey, rawList);
  }

  /// Recherche un QR code par son code court ou son URL.
  Future<ManagedQrCode?> findByCode(String codeOrUrl) async {
    final clean = _normalizeCode(codeOrUrl);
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
    // Si c'est une URL de redirection (ex: https://mivafid.app/q/MVF-8K9P), on extrait la fin
    if (s.contains('/Q/')) {
      s = s.split('/Q/').last.split('?').first;
    }
    return s;
  }

  /// Génère un lot de N QR codes physiques vierges.
  Future<List<ManagedQrCode>> generateBatch({
    required int count,
    required String batchId,
    String? defaultNotes,
  }) async {
    if (count <= 0) return [];

    final current = await getAllQrCodes();
    final existingCodes = current.map((e) => e.code.toUpperCase()).toSet();
    final rng = Random.secure();

    final newItems = <ManagedQrCode>[];
    final now = DateTime.now();

    for (int i = 0; i < count; i++) {
      String code;
      // Évite toute collision de code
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

  /// Associe une URL de destination à un QR code (Action réservée aux membres MivaFid).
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
    final all = await getAllQrCodes();
    final clean = _normalizeCode(codeOrId);
    final index = all.indexWhere(
      (e) => _normalizeCode(e.code) == clean || e.id == clean,
    );

    final now = DateTime.now();
    final formattedUrl = _formatUrl(targetUrl);

    if (index == -1) {
      // Si le code n'existe pas encore en base locale (ex: code scanné d'un lot extérieur), on le crée
      final newQr = ManagedQrCode(
        id: 'qr_${now.millisecondsSinceEpoch}',
        code: clean.startsWith('MVF-') ? clean : 'MVF-$clean',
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
    final all = await getAllQrCodes();
    final clean = _normalizeCode(codeOrId);
    final index = all.indexWhere(
      (e) => _normalizeCode(e.code) == clean || e.id == clean,
    );

    if (index == -1) return null;

    final updated = all[index].copyWith(
      status: QrCodeStatus.revoked,
    );
    all[index] = updated;
    await _saveAll(all);
    return updated;
  }

  /// Réactive un QR code révoqué.
  Future<ManagedQrCode?> reactivateQrCode(String codeOrId) async {
    final all = await getAllQrCodes();
    final clean = _normalizeCode(codeOrId);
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

  /// Incrémente le compteur de scans lors d'une redirection.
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

  /// Formate et valide que l'URL a bien un protocole `http://` ou `https://`.
  static String _formatUrl(String raw) {
    var trimmed = raw.trim();
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }
    return trimmed;
  }
}
