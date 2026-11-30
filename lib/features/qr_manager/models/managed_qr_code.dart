import 'package:flutter/foundation.dart';
import '../../../core/api/config/api_constants.dart';

/// Statut du QR code physique pré-imprimé.
enum QrCodeStatus {
  /// Imprimé mais pas encore lié à une cible / commerce.
  unassigned,

  /// Actif et redirigeant vers une cible configurée.
  assigned,

  /// Révoqué ou désactivé (ex: sticker abîmé, perdu).
  revoked;

  String get label {
    switch (this) {
      case QrCodeStatus.unassigned:
        return 'Vierge (En stock)';
      case QrCodeStatus.assigned:
        return 'Actif';
      case QrCodeStatus.revoked:
        return 'Révoqué';
    }
  }

  static QrCodeStatus fromString(String? value) {
    switch (value) {
      case 'assigned':
        return QrCodeStatus.assigned;
      case 'revoked':
        return QrCodeStatus.revoked;
      case 'unassigned':
      default:
        return QrCodeStatus.unassigned;
    }
  }
}

/// Type de destination configurée derrière le QR code.
enum QrDestinationType {
  /// Programme de fidélité MivaFid (onboarding / adhésion client).
  mivaFidProgram,

  /// Avis Google Maps (fiche établissement).
  googleReview,

  /// Réseau social (Instagram, TikTok, Facebook).
  socialMedia,

  /// Lien externe personnalisé libre (menu, site web, WhatsApp, etc.).
  customUrl;

  String get label {
    switch (this) {
      case QrDestinationType.mivaFidProgram:
        return 'Programme MivaFid';
      case QrDestinationType.googleReview:
        return 'Avis Google';
      case QrDestinationType.socialMedia:
        return 'Réseau social';
      case QrDestinationType.customUrl:
        return 'Lien personnalisé';
    }
  }

  static QrDestinationType detect(String? url) {
    if (url == null || url.isEmpty) return QrDestinationType.customUrl;
    final lower = url.toLowerCase();
    if (lower.contains('mivafid.app') ||
        lower.contains('miva-fid-client') ||
        lower.contains('/client/onboarding/join') ||
        lower.contains('/join?code=')) {
      return QrDestinationType.mivaFidProgram;
    }
    if (lower.contains('google.com/maps') || lower.contains('g.page') || lower.contains('search.google.com/local/writereview')) {
      return QrDestinationType.googleReview;
    }
    if (lower.contains('instagram.com') || lower.contains('tiktok.com') || lower.contains('facebook.com')) {
      return QrDestinationType.socialMedia;
    }
    return QrDestinationType.customUrl;
  }
}

/// Représente un QR code physique pré-imprimé et géré dynamiquement.
@immutable
class ManagedQrCode {
  /// Identifiant technique unique (UUID).
  final String id;

  /// Code court lisible imprimé sous le QR (ex: "MVF-8K9P").
  final String code;

  /// Identifiant du lot d'impression (ex: "LOT-2026-11-A").
  final String batchId;

  /// Statut du QR code.
  final QrCodeStatus status;

  /// URL de destination absolue (n'importe quelle URL valide).
  final String? targetUrl;

  /// ID du commerce lié (optionnel si c'est un lien MivaFid).
  final String? merchantId;

  /// Nom de l'établissement ou titre (ex: "Restaurant Chez Paul").
  final String? merchantName;

  /// Emplacement physique du support (ex: "Comptoir caisse", "Table 4", "Entrée").
  final String? locationLabel;

  /// Notes libres (ex: "Sticker chevalet format A6").
  final String? notes;

  /// Date de création du lot / du code.
  final DateTime createdAt;

  /// Date de première configuration / assignation sur le terrain.
  final DateTime? configuredAt;

  /// Identifiant de l'agent / membre de l'équipe MivaFid ayant configuré le QR.
  final String? configuredByStaffId;

  /// Nom ou email de l'agent MivaFid.
  final String? configuredByStaffName;

  /// Nombre total de scans enregistrés.
  final int scanCount;

  /// Date et heure du dernier scan détecté.
  final DateTime? lastScannedAt;

  const ManagedQrCode({
    required this.id,
    required this.code,
    required this.batchId,
    this.status = QrCodeStatus.unassigned,
    this.targetUrl,
    this.merchantId,
    this.merchantName,
    this.locationLabel,
    this.notes,
    required this.createdAt,
    this.configuredAt,
    this.configuredByStaffId,
    this.configuredByStaffName,
    this.scanCount = 0,
    this.lastScannedAt,
  });

  /// Indique si le QR code est utilisable et redirige vers une cible.
  bool get isConfigured => status == QrCodeStatus.assigned && targetUrl != null && targetUrl!.trim().isNotEmpty;

  /// Type de destination déduit de l'URL cible.
  QrDestinationType get destinationType => QrDestinationType.detect(targetUrl);

  /// Construit l'URL complète de redirection dynamique pour un code court.
  /// Utilise l'origine du serveur backend (`ApiConstants.apiOrigin`) par défaut
  /// pour que le scan natif depuis la caméra du téléphone atteigne `/q/{code}`.
  static String redirectUrlForCode(String code, {String? baseUrl}) {
    final origin = (baseUrl != null && baseUrl.trim().isNotEmpty)
        ? baseUrl.trim()
        : (ApiConstants.apiOrigin.isNotEmpty
            ? ApiConstants.apiOrigin
            : 'https://mivafid.app');
    final cleanOrigin =
        origin.endsWith('/') ? origin.substring(0, origin.length - 1) : origin;
    return '$cleanOrigin/q/$code';
  }

  /// Construit l'URL complète de redirection dynamique pour ce QR code.
  String buildRedirectUrl({String? baseUrl}) {
    return redirectUrlForCode(code, baseUrl: baseUrl);
  }

  ManagedQrCode copyWith({
    String? id,
    String? code,
    String? batchId,
    QrCodeStatus? status,
    String? targetUrl,
    String? merchantId,
    String? merchantName,
    String? locationLabel,
    String? notes,
    DateTime? createdAt,
    DateTime? configuredAt,
    String? configuredByStaffId,
    String? configuredByStaffName,
    int? scanCount,
    DateTime? lastScannedAt,
  }) {
    return ManagedQrCode(
      id: id ?? this.id,
      code: code ?? this.code,
      batchId: batchId ?? this.batchId,
      status: status ?? this.status,
      targetUrl: targetUrl ?? this.targetUrl,
      merchantId: merchantId ?? this.merchantId,
      merchantName: merchantName ?? this.merchantName,
      locationLabel: locationLabel ?? this.locationLabel,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      configuredAt: configuredAt ?? this.configuredAt,
      configuredByStaffId: configuredByStaffId ?? this.configuredByStaffId,
      configuredByStaffName: configuredByStaffName ?? this.configuredByStaffName,
      scanCount: scanCount ?? this.scanCount,
      lastScannedAt: lastScannedAt ?? this.lastScannedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'batch_id': batchId,
        'status': status.name,
        'target_url': targetUrl,
        'merchant_id': merchantId,
        'merchant_name': merchantName,
        'location_label': locationLabel,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
        'configured_at': configuredAt?.toIso8601String(),
        'configured_by_staff_id': configuredByStaffId,
        'configured_by_staff_name': configuredByStaffName,
        'scan_count': scanCount,
        'last_scanned_at': lastScannedAt?.toIso8601String(),
      };

  factory ManagedQrCode.fromJson(Map<String, dynamic> json) {
    return ManagedQrCode(
      id: json['id']?.toString() ?? '',
      code: json['code'] as String? ?? '',
      batchId: json['batch_id'] as String? ?? 'DEFAULT',
      status: QrCodeStatus.fromString(json['status'] as String?),
      targetUrl: json['target_url'] as String?,
      merchantId: json['merchant_id']?.toString(),
      merchantName: json['merchant_name'] as String?,
      locationLabel: json['location_label'] as String?,
      notes: json['notes'] as String?,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
      configuredAt: json['configured_at'] != null ? DateTime.tryParse(json['configured_at'] as String) : null,
      configuredByStaffId: json['configured_by_staff_id']?.toString(),
      configuredByStaffName: (json['configured_by_name'] ?? json['configured_by_staff_name']) as String?,
      scanCount: (json['scan_count'] as num?)?.toInt() ?? 0,
      lastScannedAt: json['last_scanned_at'] != null ? DateTime.tryParse(json['last_scanned_at'] as String) : null,
    );
  }
}
