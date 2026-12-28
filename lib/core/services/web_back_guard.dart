import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'app_notification_service.dart';
import 'web_back_guard_stub.dart'
    if (dart.library.js_interop) 'web_back_guard_web.dart';

/// Coordonne le bouton Retour matériel/navigateur (Web PWA & natif) afin
/// d'assurer un retour hiérarchique cohérent :
/// sous-page -> onglet parent -> onglet d'accueil -> double-appui pour quitter.
class BackNavigationCoordinator {
  BackNavigationCoordinator._();

  static GlobalKey<NavigatorState>? _navigatorKey;
  static GoRouter? _router;
  static Future<bool> Function()? _shellHandler;
  static DateTime? _lastExitAttempt;
  static bool _installed = false;

  static void install({
    required GlobalKey<NavigatorState> navigatorKey,
    required GoRouter router,
  }) {
    _navigatorKey = navigatorKey;
    _router = router;
    if (_installed) return;
    _installed = true;
    installWebBackGuardImpl(_handleWebBack);
  }

  static void registerShellHandler(Future<bool> Function() handler) {
    _shellHandler = handler;
  }

  static void unregisterShellHandler(Future<bool> Function() handler) {
    if (_shellHandler == handler) {
      _shellHandler = null;
    }
  }

  /// Retourne `true` si l'appui retour a été consommé dans l'app (ne pas quitter).
  static bool handleDoubleTapExit(BuildContext? context) {
    final now = DateTime.now();
    if (_lastExitAttempt == null ||
        now.difference(_lastExitAttempt!) > const Duration(seconds: 2)) {
      _lastExitAttempt = now;
      AppNotificationService.showInfo(
        'Appuyez à nouveau pour quitter l\'application',
        context: context,
        duration: const Duration(seconds: 2),
      );
      return true;
    }
    return false;
  }

  static Future<bool> _handleWebBack() async {
    final navState = _navigatorKey?.currentState;
    if (navState != null && navState.canPop()) {
      await navState.maybePop();
      return true;
    }

    if (_shellHandler != null) {
      return await _shellHandler!();
    }

    final router = _router;
    if (router != null) {
      final path = router.routeInformationProvider.value.uri.path;
      final fallback = _fallbackParentRoute(path);
      if (fallback != null && fallback != path) {
        router.go(fallback);
        return true;
      }
    }

    return handleDoubleTapExit(_navigatorKey?.currentContext);
  }

  static String? _fallbackParentRoute(String path) {
    // ── Marchand ────────────────────────────────────────────────────────────

    // Sous-routes imbriquées de /merchant/more/programme/*
    if (path.startsWith('/merchant/more/programme/') ||
        path.startsWith('/merchant/more/account/') ||
        path.startsWith('/merchant/more/subscription/')) {
      // ex: /merchant/more/programme/tiers → /merchant/more/programme
      final segments = path.split('/');
      if (segments.length > 4) {
        return segments.sublist(0, 5).join('/');
      }
      return '/merchant/more';
    }

    // Pages directes sous /merchant/more/*
    if (path.startsWith('/merchant/more/')) return '/merchant/more';

    // Détail client → liste clients
    if (path.startsWith('/merchant/clients/')) return '/merchant/clients';

    // Campagnes imbriquées → SMS
    if (path.startsWith('/merchant/campaigns/new/')) {
      return '/merchant/campaigns/new';
    }
    if (path.startsWith('/merchant/sms/') ||
        path.startsWith('/merchant/campaigns/')) {
      return '/merchant/sms';
    }

    // Toute autre page /merchant/* → onglet Valider (accueil marchand)
    if (path.startsWith('/merchant/') &&
        path != '/merchant' &&
        path != '/merchant/validate') {
      return '/merchant';
    }

    // ── Client ──────────────────────────────────────────────────────────────

    // Sous-pages d'édition de profil → profil → settings
    if (path.startsWith('/client/profile/edit/') ||
        path == '/client/profile/verify-password' ||
        path == '/client/profile/set-new-password') {
      return '/client/profile/edit';
    }
    if (path == '/client/profile/edit') return '/client/profile';
    if (path == '/client/profile') return '/client/settings';

    // Détail de carte → wallet
    if (path.startsWith('/client/card/')) return '/client/wallet';

    // Sous-pages settings / support / notifications → settings
    if (path.startsWith('/client/settings/') ||
        path.startsWith('/client/support/') ||
        path == '/client/notifications') {
      return '/client/settings';
    }

    // Toute autre page /client/* → wallet
    if (path.startsWith('/client/') &&
        path != '/client/wallet' &&
        path != '/client/auth' &&
        path != '/client/login' &&
        path != '/client/signup' &&
        !path.startsWith('/client/onboarding')) {
      return '/client/wallet';
    }

    // ── QR Admin ────────────────────────────────────────────────────────────
    if (path.startsWith('/qr-admin/') && path != '/qr-admin/login') {
      return '/qr-admin';
    }

    return null;
  }
}
