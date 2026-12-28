/// Compte marchand — construit depuis la charge utile `restaurant` renvoyée
/// par l'API Laravel (`RestaurantAuthController::restaurantData()`).
class RestaurantAccount {
  final String id;
  final String uuid;
  final String? name;
  final String? category;
  final String email;
  final String? phone;
  final String? oauthProvider;

  bool get isOAuthUser => oauthProvider != null && oauthProvider!.isNotEmpty;
  final String? address;
  final String? city;
  final String? country;
  final String? description;
  final String? logoUrl;
  final String? whatsapp;
  final String? instagram;
  final String? facebook;
  final String? tiktok;
  final String? qrToken;
  final String? shortCode;
  final double? latitude;
  final double? longitude;

  /// Vrai une fois le step1 (nom + catégorie) renseigné côté backend.
  final bool hasBusinessInfo;

  /// Vrai une fois le restaurant positionné sur la carte (étape localisation).
  final bool hasLocation;

  /// Horaires d'ouverture tels qu'enregistrés côté backend — clés
  /// `mon`..`sun`, chaque jour : `{open: bool, from?: "HH:MM", to?: "HH:MM"}`.
  /// Vide tant qu'aucun horaire n'a été renseigné.
  final Map<String, dynamic> openingHours;

  /// Vrai une fois le programme de fidélité créé (step2/step3) — seul
  /// signal fiable d'un onboarding réellement terminé ([hasBusinessInfo]
  /// ne couvre que step1).
  final bool hasLoyaltyProgram;

  /// `type` du programme (`stamps`/`points`/`spend`), `null` tant que
  /// l'onboarding n'a pas atteint step2.
  final String? loyaltyType;

  /// Config du programme telle qu'enregistrée à l'onboarding (couleurs,
  /// objectif, style de tampon, motif de carte, logo).
  final Map<String, dynamic> loyaltyConfig;

  /// Slug de la formule d'abonnement (`free`, `pro`...).
  final String plan;

  /// Crédit SMS restant, décrémenté à chaque campagne envoyée.
  final int smsCredits;

  /// Vrai si les notifications Push FCM ont été suspendues par un administrateur.
  final bool isFcmSuspended;

  /// Motif de suspension si spécifié par l'administrateur.
  final String? fcmSuspensionReason;

  /// Préférences de notifications marchand — clés : `new_client`, `reward`,
  /// `low_sms`, `weekly_report`, `promotions`. Toujours les 5 clés présentes
  /// (défauts appliqués côté serveur, voir `RestaurantAuthController`).
  final Map<String, bool> notificationPreferences;

  /// `restaurant` (le propriétaire, toujours admin) ou `staff` (membre de
  /// l'équipe). Absent de la réponse (comptes créés avant cette
  /// fonctionnalité) : retombe sur `restaurant`/`admin`.
  final String actorType;
  final String? staffName;
  final String staffRole;

  /// Vrai si au moins un jour d'ouverture a été renseigné — signal de
  /// complétion du profil.
  bool get hasOpeningHours =>
      openingHours.values.any((day) => day is Map && day['open'] == true);

  /// Profils des réseaux sociaux configurés :
  /// `{'facebook': {'name': 'Botega', 'link': '...'}, ...}`
  final Map<String, dynamic> socialProfiles;

  /// Vrai si au moins un réseau social est renseigné (WhatsApp, Instagram,
  /// Facebook, TikTok).
  bool get hasSocials =>
      (whatsapp?.isNotEmpty ?? false) ||
      (instagram?.isNotEmpty ?? false) ||
      (facebook?.isNotEmpty ?? false) ||
      (tiktok?.isNotEmpty ?? false) ||
      socialProfiles.values.any((p) =>
          p is Map &&
          ((p['link']?.toString().trim().isNotEmpty ?? false) ||
              (p['url']?.toString().trim().isNotEmpty ?? false)));

  const RestaurantAccount({
    required this.id,
    required this.uuid,
    this.name,
    this.category,
    required this.email,
    this.phone,
    this.oauthProvider,
    this.address,
    this.city,
    this.country,
    this.description,
    this.logoUrl,
    this.whatsapp,
    this.instagram,
    this.facebook,
    this.tiktok,
    this.socialProfiles = const {},
    this.qrToken,
    this.shortCode,
    this.latitude,
    this.longitude,
    this.hasBusinessInfo = false,
    this.hasLocation = false,
    this.openingHours = const {},
    this.hasLoyaltyProgram = false,
    this.loyaltyType,
    this.loyaltyConfig = const {},
    this.plan = 'free',
    this.smsCredits = 0,
    this.isFcmSuspended = false,
    this.fcmSuspensionReason,
    this.notificationPreferences = const {},
    this.actorType = 'restaurant',
    this.staffName,
    this.staffRole = 'admin',
  });

  static Map<String, dynamic>? _asMap(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return null;
  }

  static Map<String, bool>? _asBoolMap(dynamic value) {
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v == true));
    }
    return null;
  }

  factory RestaurantAccount.fromJson(Map<String, dynamic> json) {
    final program = _asMap(json['loyalty_program']);
    final programConfig = _asMap(program?['config']);
    final actor = _asMap(json['actor']);
    return RestaurantAccount(
      id: json['id']?.toString() ?? '',
      uuid: json['uuid']?.toString() ?? '',
      name: json['name'] as String?,
      category: json['category'] as String?,
      email: json['email']?.toString() ?? '',
      phone: json['phone'] as String?,
      oauthProvider: json['oauth_provider'] as String?,
      address: json['address'] as String?,
      city: json['city'] as String?,
      country: json['country'] as String?,
      description: json['description'] as String?,
      logoUrl: json['logo_url'] as String?,
      whatsapp: json['whatsapp'] as String?,
      instagram: json['instagram'] as String?,
      facebook: json['facebook'] as String?,
      tiktok: json['tiktok'] as String?,
      socialProfiles:
          _asMap(json['social_profiles']) ??
              _asMap(programConfig?['social_profiles']) ??
              const {},
      qrToken: json['qr_token'] as String?,
      shortCode: json['short_code'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      hasBusinessInfo: json['has_business_info'] as bool? ?? false,
      hasLocation: json['has_location'] as bool? ?? false,
      openingHours: _asMap(json['opening_hours']) ?? const {},
      hasLoyaltyProgram: json['has_loyalty_program'] as bool? ?? false,
      loyaltyType: program?['type'] as String?,
      loyaltyConfig: programConfig ?? const {},
      plan: json['plan'] as String? ?? 'free',
      smsCredits: (json['sms_credits'] as num?)?.toInt() ?? 0,
      isFcmSuspended: json['is_fcm_suspended'] as bool? ?? false,
      fcmSuspensionReason: json['fcm_suspension_reason'] as String?,
      notificationPreferences:
          _asBoolMap(json['notification_preferences']) ?? const {},
      actorType: actor?['type'] as String? ?? 'restaurant',
      staffName: actor?['name'] as String?,
      staffRole: actor?['role'] as String? ?? 'admin',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'uuid': uuid,
        'name': name,
        'category': category,
        'email': email,
        'phone': phone,
        'oauth_provider': oauthProvider,
        'address': address,
        'city': city,
        'country': country,
        'description': description,
        'logo_url': logoUrl,
        'whatsapp': whatsapp,
        'instagram': instagram,
        'facebook': facebook,
        'tiktok': tiktok,
        'social_profiles': socialProfiles,
        'qr_token': qrToken,
        'short_code': shortCode,
        'latitude': latitude,
        'longitude': longitude,
        'has_business_info': hasBusinessInfo,
        'has_location': hasLocation,
        'opening_hours': openingHours,
        'has_loyalty_program': hasLoyaltyProgram,
        'loyalty_program': loyaltyType != null
            ? {
                'type': loyaltyType,
                'config': loyaltyConfig,
              }
            : null,
        'plan': plan,
        'sms_credits': smsCredits,
        'is_fcm_suspended': isFcmSuspended,
        'fcm_suspension_reason': fcmSuspensionReason,
        'notification_preferences': notificationPreferences,
        'actor': {
          'type': actorType,
          'name': staffName,
          'role': staffRole,
        },
      };
}

