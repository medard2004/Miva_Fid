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
    if (path.startsWith('/merchant/more/')) return '/merchant/more';
    if (path.startsWith('/merchant/clients/')) return '/merchant/clients';
    if (path.startsWith('/merchant/sms/') ||
        path.startsWith('/merchant/campaigns/')) {
      return '/merchant/sms';
    }
    if (path.startsWith('/merchant/') && path != '/merchant/validate') {
      return '/merchant/validate';
    }
    if (path.startsWith('/client/card/')) return '/client/wallet';
    if (path.startsWith('/client/settings/') ||
        path.startsWith('/client/support/') ||
        path == '/client/profile' ||
        path == '/client/notifications' ||
        path == '/client/search') {
      return '/client/settings';
    }
    if (path.startsWith('/client/') &&
        path != '/client/wallet' &&
        path != '/client/auth' &&
        path != '/client/login' &&
        path != '/client/signup' &&
        !path.startsWith('/client/onboarding')) {
      return '/client/wallet';
    }
    if (path.startsWith('/qr-admin/') && path != '/qr-admin/login') {
      return '/qr-admin';
    }
    return null;
  }
}
