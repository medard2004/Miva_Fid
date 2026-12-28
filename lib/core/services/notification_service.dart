import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../notifications/notification_destination.dart';
import '../router/app_router.dart';
import 'app_notification_service.dart';
import 'web_push_interop.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._();
  factory NotificationService() => _instance;
  NotificationService._();

  static const String webVapidKey = String.fromEnvironment('FIREBASE_VAPID_KEY');

  static const String _androidChannelId = 'high_importance_channel';
  static const String _androidChannelName = 'Notifications Miva-Fid';

  final _localNotifications = FlutterLocalNotificationsPlugin();
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;
  final _tokenRefreshController = StreamController<String>.broadcast();
  StreamSubscription<String>? _messagingTokenRefreshSub;
  bool _isMerchantApp = false;
  GlobalKey<NavigatorState> _navigatorKey = rootNavigatorKey;

  Future<void> init({
    bool isMerchantApp = false,
    GlobalKey<NavigatorState>? navigatorKey,
  }) async {
    _isMerchantApp = isMerchantApp;
    if (navigatorKey != null) {
      _navigatorKey = navigatorKey;
    }

    // Sur mobile natif, on demande la permission dès le boot. Sur le Web/PWA,
    // les navigateurs exigent une action utilisateur (clic) pour afficher
    // la fenêtre d'autorisation — gérée par `WebPushPromptBanner`.
    if (!kIsWeb) {
      await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
    }

    // Local notifications setup (uniquement sur plateformes mobiles natives)
    if (!kIsWeb) {
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      const androidSettings = AndroidInitializationSettings('@drawable/ic_stat_notification');
      const iosSettings = DarwinInitializationSettings();
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );
      await _localNotifications.initialize(
        initSettings,
        // Notif locale affichée pendant que l'app est au premier plan (voir
        // `_handleForegroundMessage`) — tapée, elle doit rediriger comme
        // n'importe quel autre push.
        onDidReceiveNotificationResponse: (response) {
          _routeFromPayload(response.payload);
        },
      );

      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            _androidChannelId,
            _androidChannelName,
            description: 'Notifications push et alertes Miva-Fid',
            importance: Importance.max,
            playSound: true,
            enableVibration: true,
          ),
        );
        await androidPlugin.requestNotificationsPermission();
      }
    }

    // Handle foreground messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Relais sécurisé de rotation du token FCM une fois Firebase initialisé
    _messagingTokenRefreshSub ??=
        _messaging.onTokenRefresh.listen(_tokenRefreshController.add);

    // App en arrière-plan, ramenée au premier plan par un tap sur le push.
    FirebaseMessaging.onMessageOpenedApp.listen(_routeForMessage);

    // App tuée, relancée par un tap sur le push (seul point d'entrée pour ce
    // cas côté `firebase_messaging` — pas d'équivalent `onMessageOpenedApp`).
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _routeForMessage(initialMessage);
    }
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    final notification = message.notification;
    final data = message.data;
    final type = data['type'] as String? ?? '';
    final notificationId = data['notification_id'] as String?;

    const merchantTypes = {
      'merchant_new_client',
      'merchant_low_sms',
      'merchant_weekly_report',
    };
    const warningTypes = {
      'stamp_removed',
      'points_removed',
      'cashback_redeemed',
    };
    const campaignTypes = {
      'campaign',
      'admin_broadcast',
    };

    if (!_isMerchantApp && merchantTypes.contains(type)) return;

    if (notificationId != null &&
        AppNotificationService.hasBeenSeen(notificationId)) {
      return;
    }

    final title = notification?.title ?? data['title']?.toString() ?? '';
    final body = notification?.body ?? data['body']?.toString() ?? '';
    if (body.isEmpty && title.isEmpty) return;

    // Affiche toujours une notification push système (même au premier plan),
    // tout en conservant les notifications in-app ci-dessous.
    await _showForegroundPushNotification(
      title: title.isNotEmpty ? title : 'Miva-Fid',
      body: body.isNotEmpty ? body : title,
      data: data,
    );

    final restaurantName = data['restaurant_name']?.toString();
    final restaurantLogo = data['restaurant_logo']?.toString();

    // Cas spéciaux : campagnes marchandes — toast façon vignette Instagram
    if (campaignTypes.contains(type)) {
      final campaignId =
          ((data['campaign_id'] ?? data['id'] ?? notificationId)?.toString() ??
              '')
              .trim();
      final imageUrl = data['image_url'] as String?;
      if (campaignId.isNotEmpty) {
        AppNotificationService.showCampaign(
          title: title.isEmpty ? 'Nouvelle offre' : title,
          body: body.isNotEmpty ? body : title,
          campaignId: campaignId,
          imageUrl: imageUrl,
          restaurantName: restaurantName,
          restaurantLogo: restaurantLogo,
          notificationId: notificationId,
          notificationData: data,
        );
        return;
      }
    }

    AppNotificationService.markSeen(notificationId);

    final isWarning = warningTypes.contains(type);
    if ((restaurantName != null && restaurantName.isNotEmpty) ||
        (restaurantLogo != null && restaurantLogo.isNotEmpty)) {
      AppNotificationService.showEstablishmentNotification(
        title: title,
        body: body.isNotEmpty ? body : title,
        restaurantName: restaurantName,
        restaurantLogo: restaurantLogo,
        isWarning: isWarning,
        notificationData: data,
      );
      return;
    }

    final messageText = body.isNotEmpty ? body : title;
    if (isWarning) {
      AppNotificationService.showWarning(messageText);
    } else {
      AppNotificationService.showSuccess(messageText);
    }
  }

  Future<void> _showForegroundPushNotification({
    required String title,
    required String body,
    required Map<String, dynamic> data,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;

    try {
      final id = DateTime.now().millisecondsSinceEpoch.remainder(1 << 31);
      final payload = jsonEncode({...data, 'title': title, 'body': body});

      await _localNotifications.show(
        id,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _androidChannelId,
            _androidChannelName,
            channelDescription: 'Notifications push et alertes Miva-Fid',
            importance: Importance.max,
            priority: Priority.high,
            icon: '@drawable/ic_stat_notification',
            playSound: true,
            enableVibration: true,
          ),
        ),
        payload: payload,
      );
    } catch (e) {
      debugPrint('[notification_service] Erreur affichage push foreground: $e');
    }
  }

  void _routeFromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      final merged = (jsonDecode(payload) as Map).cast<String, dynamic>();
      _route(data: merged, title: merged['title'] as String? ?? '', body: merged['body'] as String? ?? '');
    } catch (e) {
      debugPrint('[notification_service] Erreur décodage payload notification: $e');
      // Payload malformé (ancienne version de l'app, format inattendu) :
      // pas de redirection plutôt qu'un crash.
    }
  }

  void _routeForMessage(RemoteMessage message) {
    _route(
      data: message.data,
      title: message.notification?.title ?? '',
      body: message.notification?.body ?? '',
    );
  }

  /// Destination ouverte au clic sur un push — voir
  /// `resolveNotificationDestination`, seule source de vérité pour la
  /// politique de navigation (partagée avec le tap dans la boîte in-app).
  void _route({required Map<String, dynamic> data, required String title, required String body}) {
    final context = _navigatorKey.currentContext;
    if (context == null) return;

    final type = data['type'] as String? ?? '';
    final destination = resolveNotificationDestination(
      type: type,
      data: data,
      title: title,
      body: body,
    );
    navigateToNotificationDestination(context, destination);
  }

  Future<WebPushPermissionState> getWebPermissionState() async {
    if (!kIsWeb) return WebPushPermissionState.unsupported;
    // Lire directement le statut réel du navigateur (synchrone via JS interop)
    // sans attendre le chargement complet de Firebase SDK.
    final jsState = await getWebPushState();
    if (jsState != WebPushPermissionState.unsupported) {
      return jsState;
    }
    if (Firebase.apps.isEmpty) return WebPushPermissionState.unsupported;
    try {
      final settings = await _messaging.getNotificationSettings();
      return switch (settings.authorizationStatus) {
        AuthorizationStatus.authorized ||
        AuthorizationStatus.provisional =>
          WebPushPermissionState.granted,
        AuthorizationStatus.denied => WebPushPermissionState.denied,
        AuthorizationStatus.notDetermined => WebPushPermissionState.promptable,
      };
    } catch (e) {
      debugPrint('[notification_service] Erreur check permission web: $e');
      return WebPushPermissionState.unsupported;
    }
  }

  Future<bool> hasPromptableWebPermission() async {
    final state = await getWebPermissionState();
    return state == WebPushPermissionState.promptable;
  }

  Future<bool> requestPermissionFromUserGesture() async {
    if (kIsWeb) {
      final res = await requestWebPushPermission();
      if (res != 'unsupported') {
        if (res == 'granted') {
          unawaited(ensureMessagingServiceWorkerReady());
          return true;
        }
        return false;
      }
    }
    if (Firebase.apps.isEmpty) return false;
    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (e) {
      debugPrint('[notification_service] Erreur requestPermission web: $e');
      return false;
    }
  }

  Future<String?> getToken() async {
    if (Firebase.apps.isEmpty) return null;
    if (kIsWeb) {
      if (webVapidKey.isEmpty) {
        debugPrint(
          '[notification_service] FIREBASE_VAPID_KEY non défini : le push Web/PWA nécessite --dart-define=FIREBASE_VAPID_KEY=...',
        );
      }
      return _messaging.getToken(
        vapidKey: webVapidKey.isNotEmpty ? webVapidKey : null,
      );
    }
    return _messaging.getToken();
  }

  Stream<String> get onTokenRefresh => _tokenRefreshController.stream;

  Future<void> dispose() async {
    await _messagingTokenRefreshSub?.cancel();
    _messagingTokenRefreshSub = null;
    await _tokenRefreshController.close();
  }

  Future<void> showLocalNotification({
    required String title,
    required String body,
  }) async {
    if (kIsWeb) return;
    const androidDetails = AndroidNotificationDetails(
      'mivafid_channel',
      'Miva-Fid',
      channelDescription: 'Notifications Miva-Fid',
      importance: Importance.high,
      priority: Priority.high,
    );
    const iosDetails = DarwinNotificationDetails();
    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );
    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      details,
    );
  }
}
