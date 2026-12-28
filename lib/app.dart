import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:toastification/toastification.dart';

import 'core/api/providers/api_providers.dart';
import 'core/errors/error_messages.dart';
import 'core/router/app_router.dart';
import 'core/services/app_notification_service.dart';
import 'core/services/proximity_client_service.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/pwa_lifecycle_watcher.dart';
import 'features/client/providers/app_providers.dart';
import 'features/client/providers/settings_provider.dart';
import 'features/merchant/providers/merchant_auth_provider.dart';
import 'l10n/gen/app_localizations.dart';

class MivaFidApp extends ConsumerWidget {
  const MivaFidApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);

    // Initialise le service de géolocalisation de proximité client (économique et automatique)
    ref.watch(proximityClientServiceProvider);

    // Le module client a son propre design system sensible au mode sombre
    // (lib/features/client/core/theme/app_colors.dart), piloté à la main
    // plutôt que via Theme.of. `appBrightnessProvider` résout le mode
    // choisi contre la luminosité système — et suit ses changements en
    // direct — puis synchronise les tokens d'AppColors ; l'observer ici
    // garantit que l'arbre est reconstruit à chaque bascule.
    ref.watch(appBrightnessProvider);

    // Un 401 remonté par l'intercepteur signale ici que le token stocké n'est
    // plus accepté. On vide la session : la garde du routeur, abonnée à
    // `authProvider`, renvoie alors vers l'écran de connexion.
    //
    // Plusieurs appels réseau peuvent être en vol au moment où la session
    // expire (écrans qui chargent chacun leurs propres données) : chacun
    // reçoit son propre 401 et incrémente ce compteur séparément. Sans le
    // garde `isAuthenticated` ci-dessous, chaque incrément rejouait
    // `clearSession()` + un toast — plusieurs "session expirée" pour un seul
    // événement réel. Une fois la session vidée par le premier 401,
    // `isAuthenticated` passe à `false` et les 401 suivants du même sursaut
    // sont ignorés silencieusement.
    ref.listen<int>(sessionExpiredProvider, (previous, next) {
      if (previous != null &&
          next > previous &&
          ref.read(authProvider).isAuthenticated) {
        ref.read(authProvider.notifier).clearSession();
        AppNotificationService.showError(ErrorMessages.sessionExpired);
      }
    });
    ref.listen<int>(merchantSessionExpiredProvider, (previous, next) {
      if (previous != null &&
          next > previous &&
          ref.read(merchantAuthProvider).isAuthenticated) {
        ref.read(merchantAuthProvider.notifier).clearSession();
        AppNotificationService.showError(ErrorMessages.sessionExpired);
      }
    });

    return ToastificationWrapper(
      config: AppNotificationService.defaultWrapperConfig,
      child: MaterialApp.router(
        title: 'Miva-Fid',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeMode,
        locale: locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        // Les messages d'erreur sont produits hors de l'arbre de widgets
        // (providers, intercepteur HTTP) : ils n'ont pas de `BuildContext` pour
        // atteindre `AppLocalizations`. On leur pousse la table de la langue
        // courante ici, au même endroit et pour la même raison que la
        // synchronisation de `AppColors` avec le mode sombre.
        builder: (context, child) {
          ErrorMessages.bind(AppLocalizations.of(context)!);
          return PwaLifecycleWatcher(
            child: child ?? const SizedBox.shrink(),
          );
        },
      ),
    );
  }
}
