class CampaignModel {
  const CampaignModel({
    required this.id,
    required this.merchantId,
    required this.type,
    this.title = '',
    required this.message,
    this.imageUrl,
    this.recipientType,
    this.recipientIds,
    this.recipientsCount = 0,
    this.deliveredCount = 0,
    this.failedCount = 0,
    this.status = 'draft',
    this.scheduledAt,
    this.sentAt,
    required this.createdAt,
    this.draftStep = 1,
  });

  final String id;
  final String merchantId;
  final String type;
  final String title;
  final String message;
  final String? imageUrl;
  final String? recipientType; // 'all'|'near_reward'|'inactive'|'manual'
  final List<String>? recipientIds;
  final int recipientsCount;

  /// Nombre de destinataires réellement notifiés avec succès (push FCM
  /// délivré) — vient de `notification_logs`, distinct de [recipientsCount]
  /// (la cible calculée à la création, avant tout envoi).
  final int deliveredCount;

  /// Nombre d'échecs (pas de token enregistré, envoi FCM rejeté...).
  final int failedCount;
  final String status; // 'draft'|'sent'|'scheduled'
  final DateTime? scheduledAt;
  final DateTime? sentAt;
  final DateTime createdAt;
  final int draftStep;

  bool get isDraft => status == 'draft';
  bool get isQueued => status == 'queued';
  bool get isSending => status == 'sending';
  bool get isFailed => status == 'failed';
  bool get isPendingDelivery => isQueued || isSending;
  bool get isSent => status == 'sent';
  bool get isScheduled => status == 'scheduled';

  CampaignModel copyWith({
    String? id,
    String? merchantId,
    String? type,
    String? title,
    String? message,
    String? imageUrl,
    String? recipientType,
    List<String>? recipientIds,
    int? recipientsCount,
    int? deliveredCount,
    int? failedCount,
    String? status,
    DateTime? scheduledAt,
    DateTime? sentAt,
    DateTime? createdAt,
    int? draftStep,
  }) {
    return CampaignModel(
      id: id ?? this.id,
      merchantId: merchantId ?? this.merchantId,
      type: type ?? this.type,
      title: title ?? this.title,
      message: message ?? this.message,
      imageUrl: imageUrl ?? this.imageUrl,
      recipientType: recipientType ?? this.recipientType,
      recipientIds: recipientIds ?? this.recipientIds,
      recipientsCount: recipientsCount ?? this.recipientsCount,
      deliveredCount: deliveredCount ?? this.deliveredCount,
      failedCount: failedCount ?? this.failedCount,
      status: status ?? this.status,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      sentAt: sentAt ?? this.sentAt,
      createdAt: createdAt ?? this.createdAt,
      draftStep: draftStep ?? this.draftStep,
    );
  }

  /// Construit une campagne depuis `GET /merchant/campaigns`. Les dates y
  /// arrivent au format SQL comme ISO selon l'origine (colonne brute ou
  /// accesseur), d'où le `tryParse` plutôt qu'un `parse` strict.
  factory CampaignModel.fromJson(Map<String, dynamic> json) {
    DateTime? date(String key) {
      final parsed = DateTime.tryParse(json[key]?.toString() ?? '');
      return parsed?.toLocal();
    }

    int asInt(String key, [int fallback = 0]) {
      final v = json[key];
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v?.toString() ?? '') ?? fallback;
    }

    return CampaignModel(
      id: (json['id'] ?? '').toString(),
      merchantId: json['merchant_id']?.toString() ?? '',
      type: json['type']?.toString() ?? 'promotion',
      title: json['title']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      imageUrl: json['image_url']?.toString(),
      recipientType: json['recipient_type']?.toString(),
      recipientIds: json['recipient_ids'] is List
          ? (json['recipient_ids'] as List).map((e) => e.toString()).toList()
          : null,
      recipientsCount: asInt('recipients_count'),
      deliveredCount: asInt('delivered_count'),
      failedCount: asInt('failed_count'),
      status: json['status']?.toString() ?? 'draft',
      scheduledAt: date('scheduled_at'),
      sentAt: date('sent_at'),
      createdAt: date('created_at') ?? DateTime.now(),
      draftStep: asInt('draft_step', 1),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'merchant_id': merchantId,
      'type': type,
      'title': title,
      'message': message,
      'image_url': imageUrl,
      'recipient_type': recipientType,
      'recipient_ids': recipientIds,
      'recipients_count': recipientsCount,
      'delivered_count': deliveredCount,
      'failed_count': failedCount,
      'status': status,
      'scheduled_at': scheduledAt?.toUtc().toIso8601String(),
      'sent_at': sentAt?.toUtc().toIso8601String(),
      'created_at': createdAt.toUtc().toIso8601String(),
      'draft_step': draftStep,
    };
  }
}
