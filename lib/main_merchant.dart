import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app_merchant.dart';
import 'core/router/merchant_router.dart';
import 'core/services/app_notification_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/pwa_install_service.dart';
import 'core/utils/loading_overlay_service.dart';
import 'firebase_options.dart';

/// Point d'entrée principal pour l'application Marchand (Web PWA & mobile).
///
/// Démarre exclusivement sur l'espace marchand, initialise les notifications
/// (push Web + natif) et Firebase.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  AppNotificationService.navigatorKey = merchantNavigatorKey;
  LoadingOverlayService.navigatorKey = merchantNavigatorKey;

  if (kIsWeb) {
    usePathUrlStrategy();
  }

  // Initialisation Firebase + notifications en arrière-plan pour ne jamais
  // retarder le premier rendu Flutter.
  unawaited(
    Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).then((_) {
      return NotificationService().init(
        isMerchantApp: true,
        navigatorKey: merchantNavigatorKey,
      );
    }).catchError((Object error, StackTrace stackTrace) {
      if (kDebugMode) {
        debugPrint('Firebase/Notifications non initialisé : $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }),
  );

  if (kIsWeb) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      PwaInstallService.removeWebSplash();
    });
  }

  runApp(const ProviderScope(child: MivaFidMerchantApp()));
}

