import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../merchant/providers/merchant_auth_provider.dart';
import '../data/qr_manager_repository.dart';
import '../models/managed_qr_code.dart';
import 'qr_admin_auth_provider.dart';

/// Provider du repository de gestion des QR codes.
final qrManagerRepositoryProvider = Provider<QrManagerRepository>((ref) {
  return QrManagerRepository();
});

/// Provider vérifiant si l'utilisateur connecté est un membre autorisé de l'équipe MivaFid.
final isStaffMemberProvider = Provider<bool>((ref) {
  // 1. Session admin QR dédiée (qrcodeadmin@gmail.com)
  final qrAdminAuth = ref.watch(qrAdminAuthProvider);
  if (qrAdminAuth.isAuthenticated) return true;

  // 2. Compte merchant connecté rôle admin ou staff
  final merchantAuth = ref.watch(merchantAuthProvider);
  if (!merchantAuth.isAuthenticated) return false;
  final restaurant = merchantAuth.restaurant;
  if (restaurant == null) return false;

  final isStaffActor = restaurant.actorType == 'staff';
  final isAdminRole = restaurant.staffRole == 'admin';

  return isStaffActor || isAdminRole;
});

/// Notifier d'état pour la liste et le cycle de vie des QR codes physiques.
class QrCodesNotifier extends StateNotifier<AsyncValue<List<ManagedQrCode>>> {
  final QrManagerRepository _repository;

  QrCodesNotifier(this._repository) : super(const AsyncValue.loading()) {
    loadAll();
  }

  Future<void> loadAll() async {
    state = const AsyncValue.loading();
    try {
      final items = await _repository.getAllQrCodes();
      state = AsyncValue.data(items);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// Génère un nouveau lot de QR codes physiques vierges.
  Future<List<ManagedQrCode>> generateBatch({
    required int count,
    required String batchId,
    String? defaultNotes,
  }) async {
    final generated = await _repository.generateBatch(
      count: count,
      batchId: batchId,
      defaultNotes: defaultNotes,
    );
    await loadAll();
    return generated;
  }

  /// Associe une URL cible (n'importe quelle URL) à un QR code.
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
    final updated = await _repository.assignTargetUrl(
      codeOrId: codeOrId,
      targetUrl: targetUrl,
      merchantId: merchantId,
      merchantName: merchantName,
      locationLabel: locationLabel,
      notes: notes,
      staffId: staffId,
      staffName: staffName,
    );
    await loadAll();
    return updated;
  }

  /// Révoque un QR code.
  Future<void> revoke(String codeOrId) async {
    await _repository.revokeQrCode(codeOrId);
    await loadAll();
  }

  /// Réactive un QR code révoqué.
  Future<void> reactivate(String codeOrId) async {
    await _repository.reactivateQrCode(codeOrId);
    await loadAll();
  }

  /// Supprime un QR code.
  Future<void> delete(String codeOrId) async {
    await _repository.deleteQrCode(codeOrId);
    await loadAll();
  }
}

final qrCodesProvider =
    StateNotifierProvider<QrCodesNotifier, AsyncValue<List<ManagedQrCode>>>((ref) {
  return QrCodesNotifier(ref.watch(qrManagerRepositoryProvider));
});

/// Statistiques agrégées des QR codes
class QrManagerStats {
  final int totalCount;
  final int unassignedCount;
  final int assignedCount;
  final int revokedCount;
  final int totalScans;

  const QrManagerStats({
    this.totalCount = 0,
    this.unassignedCount = 0,
    this.assignedCount = 0,
    this.revokedCount = 0,
    this.totalScans = 0,
  });
}

final qrStatsProvider = Provider<QrManagerStats>((ref) {
  final qrCodesAsync = ref.watch(qrCodesProvider);
  return qrCodesAsync.maybeWhen(
    data: (list) {
      int unassigned = 0;
      int assigned = 0;
      int revoked = 0;
      int scans = 0;

      for (final item in list) {
        scans += item.scanCount;
        switch (item.status) {
          case QrCodeStatus.unassigned:
            unassigned++;
            break;
          case QrCodeStatus.assigned:
            assigned++;
            break;
          case QrCodeStatus.revoked:
            revoked++;
            break;
        }
      }

      return QrManagerStats(
        totalCount: list.length,
        unassignedCount: unassigned,
        assignedCount: assigned,
        revokedCount: revoked,
        totalScans: scans,
      );
    },
    orElse: () => const QrManagerStats(),
  );
});
