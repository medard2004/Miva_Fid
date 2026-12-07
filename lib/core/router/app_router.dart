import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../api/storage/local_preferences.dart';
import '../utils/qr_link_helper.dart';
import '../../features/client/core/router/app_route_observer.dart' as client_router;
import '../../features/client/core/router/tab_transition_direction.dart';
import '../../features/client/core/theme/app_motion.dart' as client_motion;
import '../../features/client/auth/auth_screen.dart';
import '../../features/client/auth/create_password_screen.dart';
import '../../features/client/auth/forgot_password_screen.dart' as client_forgot;
import '../../features/client/auth/reset_password_screen.dart';
import '../../features/client/splash/splash_screen.dart';
import '../../features/client/providers/app_providers.dart';
import '../../features/client/providers/app_startup_provider.dart';
import '../../features/merchant/providers/merchant_auth_provider.dart';
import '../../features/client/auth/otp_screen.dart';
import '../../features/client/auth/signup_screen.dart';
import '../../features/client/auth/complete_social_profile_screen.dart';
import '../../features/client/onboarding/onboarding_screen.dart';
import '../../features/client/onboarding/qr_scan_screen.dart';
import '../../features/client/onboarding/join_restaurant_screen.dart';
import '../../features/client/wallet/wallet_dashboard_screen.dart';
import '../../features/client/wallet/wallet_search_screen.dart';
import '../../features/client/card_detail/card_detail_screen.dart';
import '../../features/client/card_detail/card_unlocked_rewards_screen.dart';
import '../../features/client/card_detail/merchant_map_screen.dart';
import '../../features/client/rewards/rewards_screen.dart';
import '../../features/client/campaign/campaign_detail_screen.dart';
import '../../features/client/campaign/review_screen.dart';
import '../../models/campaign_model.dart';
import '../../features/client/referral/referral_screen.dart';
import '../../features/client/rewards/welcome_reward_surprise_screen.dart';
import '../../features/client/profile/profile_screen.dart';
import '../../features/client/profile/edit_profile_screen.dart';
import '../../features/client/profile/edit_field_screen.dart';
import '../../features/client/profile/edit_birthdate_screen.dart';
import '../../features/client/profile/verify_current_password_screen.dart';
import '../../features/client/profile/set_new_password_screen.dart';
import '../../features/client/settings/settings_screen.dart' as client_settings;
import '../../features/client/settings/notifications_settings_screen.dart';
import '../../features/client/settings/language_settings_screen.dart';
import '../../features/client/settings/appearance_settings_screen.dart';
import '../../features/client/settings/help_center_screen.dart';
import '../../features/client/settings/about_screen.dart';
import '../../features/client/support/contact_screen.dart';
import '../../features/client/support/report_bug_screen.dart';
import '../../features/client/legal/legal_screen.dart';
import '../../features/client/notifications/notifications_screen.dart';
import '../../features/client/widgets/shared/app_shell.dart';

import '../../features/merchant/screens/clients_screen.dart';
import '../../features/merchant/screens/client_detail_screen.dart';
import '../../features/merchant/screens/dashboard_screen.dart';
import '../../features/merchant/screens/merchant_shell.dart';
import '../../features/merchant/screens/more_screen.dart';
import '../../features/merchant/screens/programme_screen.dart';
import '../../features/merchant/screens/programme_tiers_screen.dart';
import '../../features/merchant/screens/programme_rules_screen.dart';
import '../../features/merchant/screens/programme_design_screen.dart';
import '../../features/merchant/screens/qr_code_screen.dart';
import '../../features/merchant/screens/account_category_screen.dart';
import '../../features/merchant/screens/profile_screen.dart' as merchant_profile;
import '../../features/merchant/screens/subscription_screen.dart';
import '../../features/merchant/screens/team_screen.dart';
import '../../features/merchant/screens/notifications_screen.dart' as merchant_notifs;
import '../../features/merchant/screens/preferences_screen.dart';
import '../../features/merchant/screens/language_theme_screen.dart';
import '../../features/merchant/screens/sms_campaign_screen.dart';
import '../../features/merchant/screens/merchant_offline_screen.dart';
import '../../features/merchant/screens/sms_conversation_screen.dart';
import '../../features/merchant/screens/sms_campaign_detail_screen.dart';
import '../../features/merchant/screens/sms_campaign_compose_screen.dart';
import '../../features/merchant/screens/campaign_type_screen.dart';
import '../../features/merchant/screens/campaign_content_screen.dart';
import '../../features/merchant/screens/campaign_recipients_screen.dart';
import '../../features/merchant/screens/campaign_summary_screen.dart';
import '../../features/merchant/screens/validate_screen.dart';
import '../../features/merchant/screens/vitrine_screen.dart';
import '../../features/merchant/screens/opening_hours_screen.dart';
import '../../features/merchant/screens/socials_screen.dart';
import '../../features/merchant/screens/birthday_reward_screen.dart';
import '../../features/merchant/screens/referral_reward_screen.dart';
import '../../features/merchant/screens/referrals_screen.dart';
import '../../features/merchant/screens/welcome_reward_screen.dart';
import '../../features/merchant/screens/cashback_settings_screen.dart';
import '../../features/merchant/screens/change_password_screen.dart';
import '../../features/merchant/screens/reviews_screen.dart';
import '../../features/merchant/screens/proximity_notification_screen.dart';
import '../../features/qr_manager/providers/qr_admin_auth_provider.dart';
import '../../features/qr_manager/screens/qr_admin_login_screen.dart';
import '../../features/qr_manager/screens/qr_admin_shell_screen.dart';
import '../../features/qr_manager/screens/qr_redirect_screen.dart';
import '../../features/onboarding/screens/forgot_password_screen.dart';
import '../../features/onboarding/screens/merchant_auth_screen.dart';
import '../../features/onboarding/screens/merchant_location_map_screen.dart';
import '../../features/onboarding/screens/merchant_location_screen.dart';
import '../../features/onboarding/screens/merchant_step1_screen.dart';
import '../../features/onboarding/screens/merchant_step2_screen.dart';
import '../../features/onboarding/screens/merchant_step3_screen.dart';
import '../../features/onboarding/screens/merchant_review_screen.dart';
import '../../features/onboarding/screens/merchant_verify_otp_screen.dart';
import '../../features/onboarding/screens/merchant_reset_password_screen.dart';
import '../../features/onboarding/screens/qr_success_screen.dart';
import '../../features/onboarding/screens/profile_onboarding_screen.dart';
import '../../features/onboarding/screens/role_selection_screen.dart';

part 'app_router.g.dart';

/// Transition des onglets de la coquille client — léger slide horizontal
/// orienté selon le sens du changement d'onglet, combiné à un fondu et un
/// scale discret.
CustomTransitionPage<void> _clientTabFadePage(GoRouterState state, Widget child) {
  final direction = tabSlideDirection;
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: client_motion.AppMotion.pageDuration,
    reverseTransitionDuration: client_motion.AppMotion.pageReverseDuration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(parent: animation, curve: client_motion.AppMotion.pageCurve);
      final slide = Tween<Offset>(
        begin: Offset(0.035 * direction, 0),
        end: Offset.zero,
      ).animate(curved);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: slide,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.98, end: 1.0).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
}

/// Extrait le `code` (ou `qr_token`) d'adhésion depuis les query params de
/// l'URL (scan appareil photo) ou depuis `state.extra` (scanner intégré).
String? _extractJoinCode(GoRouterState state) {
  final queryCode = state.uri.queryParameters['code'];
  if (queryCode != null && queryCode.trim().isNotEmpty) {
    return QrLinkHelper.extractQrToken(queryCode);
  }
  final extra = state.extra;
  String? raw;
  if (extra is Map<String, dynamic>) {
    raw = extra['code'] as String?;
  } else if (extra is String) {
    raw = extra;
  }
  if (raw == null || raw.trim().isEmpty) return null;
  return QrLinkHelper.extractQrToken(raw);
}

/// Construit l'écran OTP depuis les données `extra` du router.
///
/// L'OTP ne sert plus qu'à la réinitialisation du mot de passe : le seul
/// paramètre attendu est le numéro auquel le code a été envoyé.
OtpScreen _buildClientOtpScreen(GoRouterState state) {
  final extra = state.extra;
  final phone = switch (extra) {
    {'phone': final String p} => p,
    final String p => p,
    _ => '',
  };
  return OtpScreen(phoneNumber: phone);
}

/// Construit l'écran de nouveau mot de passe depuis les données `extra`.
///
/// `identifier` et `reset_token` viennent de l'écran OTP. Sans eux l'appel
/// serait refusé par le serveur : on renvoie alors vers le début du parcours.
Widget _buildClientResetPasswordScreen(GoRouterState state) {
  final extra = state.extra;
  if (extra is Map &&
      extra['identifier'] is String &&
      extra['reset_token'] is String) {
    return ResetPasswordScreen(
      identifier: extra['identifier'] as String,
      resetToken: extra['reset_token'] as String,
    );
  }
  return const client_forgot.ForgotPasswordScreen();
}

/// Clé du navigateur racine.
///
/// Nécessaire à [AppNotificationService] et [LoadingOverlayService], qui doivent insérer
/// une entrée d'overlay depuis en dehors de l'arbre de widgets (typiquement
/// depuis un provider, en réponse à une erreur réseau).
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

/// Passerelle entre Riverpod et `go_router` : traduit un changement de session
/// en notification que le routeur sait écouter.
class _AuthRefreshNotifier extends ChangeNotifier {
  _AuthRefreshNotifier(AppRouterRef ref) {
    ref.listen<AsyncValue<AppStartupState>>(
      appStartupProvider,
      (_, __) => notifyListeners(),
    );
    ref.listen<AuthState>(
      authProvider,
      (previous, next) {
        if (previous?.isAuthenticated != next.isAuthenticated) {
          notifyListeners();
        }
      },
    );
    ref.listen<MerchantAuthState>(
      merchantAuthProvider,
      (previous, next) {
        if (previous?.isAuthenticated != next.isAuthenticated) {
          notifyListeners();
        }
      },
    );
    ref.listen<QrAdminAuthState>(
      qrAdminAuthProvider,
      (previous, next) {
        if (previous?.isAuthenticated != next.isAuthenticated ||
            previous?.isInitialized != next.isInitialized) {
          notifyListeners();
        }
      },
    );
  }
}

/// Routes du module client accessibles sans session.
const _clientPublicRoutes = {
  '/client/auth',
  '/client/login',
  '/client/signup',
  '/client/create-password',
  '/client/otp',
  '/client/forgot-password',
  '/client/reset-password',
  '/client/onboarding',
};

/// Écrans d'entrée du parcours marchand (intro + connexion/inscription) —
/// sans intérêt pour un marchand déjà authentifié.
const _merchantEntryRoutes = {
  '/onboarding/merchant',
  '/auth/merchant/auth',
};

/// Étapes de complétion du profil business marchand, atteignables tant que
/// l'inscription n'est pas terminée (`hasBusinessInfo == false`).
const _merchantOnboardingRoutes = {
  '/auth/merchant/step1',
  '/auth/merchant/location',
  '/auth/merchant/step2',
  '/auth/merchant/step3',
  '/auth/merchant/review',
  '/auth/merchant/success',
};

@Riverpod(keepAlive: true)
GoRouter appRouter(AppRouterRef ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    observers: [client_router.routeObserver],
    // Réévalue les redirections dès que la session change : c'est ce qui fait
    // sortir l'utilisateur du wallet quand un 401 vide l'état.
    refreshListenable: _AuthRefreshNotifier(ref),
    redirect: (context, state) {
      final location = state.matchedLocation;

      // Espace indépendant de gestion des QR codes
      if (location.startsWith('/qr-admin')) {
        final qrAuth = ref.read(qrAdminAuthProvider);
        if (!qrAuth.isInitialized) return null;
        if (!qrAuth.isAuthenticated && location != '/qr-admin/login') {
          return '/qr-admin/login';
        }
        if (qrAuth.isAuthenticated && location == '/qr-admin/login') {
          return '/qr-admin';
        }
        return null;
      }

      // Les liens courts de QR codes (/q/:code) gèrent leur propre logique (public vs staff)
      if (location.startsWith('/q/')) {
        return null;
      }

      if (location != '/splash' && ref.read(appStartupProvider).isLoading) {
        return null;
      }

      // Dashboard marchand : accès protégé par le token Sanctum obtenu à
      // l'inscription/connexion (voir `/auth/merchant/*`), et par la
      // complétude de l'onboarding — sans ce deuxième filtre, un marchand
      // qui saute une étape (ex. localisation) via un lien direct atterrit
      // sur un dashboard incomplet.
      if (location.startsWith('/merchant/') || location == '/merchant') {
        final merchantAuth = ref.read(merchantAuthProvider);
        if (!merchantAuth.isAuthenticated) return '/auth/merchant/auth';
        final restaurant = merchantAuth.restaurant;
        if (!(restaurant?.hasBusinessInfo ?? false)) return '/auth/merchant/step1';
        if (!(restaurant?.hasLocation ?? false)) return '/auth/merchant/location';
        if (!(restaurant?.hasLoyaltyProgram ?? false)) return '/auth/merchant/step2';

        // Opérateur : uniquement l'écran de validation, jamais le dashboard,
        // la clientèle, les campagnes ou la configuration (voir spec équipe).
        // Le changement de mot de passe et le profil restent accessibles :
        // sans eux, le menu compte de l'opérateur sur `/merchant/validate`
        // mènerait à des routes aussitôt renvoyées ici.
        final isAdmin = ref.read(isAdminProvider);
        final isOperatorReachable = location == '/merchant' ||
            location == '/merchant/validate' ||
            location.startsWith('/merchant/validate') ||
            location == '/merchant/more/change-password' ||
            location == '/merchant/more/profile';
        if (!isAdmin && !isOperatorReachable) {
          return '/merchant';
        }

        return null;
      }

      // Marchand déjà connecté : plus de raison de repasser par l'intro ou
      // l'écran connexion/inscription. Si l'inscription business est déjà
      // complète on renvoie au dashboard, sinon on reprend directement à
      // l'étape où le marchand s'était arrêté.
      if (_merchantEntryRoutes.contains(location) ||
          _merchantOnboardingRoutes.contains(location)) {
        final merchantAuth = ref.read(merchantAuthProvider);
        if (merchantAuth.isAuthenticated) {
          // `/auth/merchant/success` est l'écran d'arrivée juste après la
          // création du programme : le renvoyer directement à la validation
          // priverait le marchand de son QR code et de la feuille comptoir.
          if ((merchantAuth.restaurant?.hasLoyaltyProgram ?? false) &&
              location != '/auth/merchant/success') {
            return '/merchant/validate';
          }
          if (_merchantEntryRoutes.contains(location)) {
            return '/auth/merchant/step1';
          }
        } else if (_merchantOnboardingRoutes.contains(location)) {
          // Les étapes de complétion écrivent toutes sur le compte
          // authentifié : sans session, elles n'aboutiraient qu'à des 401.
          return '/auth/merchant/auth';
        }
      }

      if (!location.startsWith('/client/')) return null;

      final isAuthenticated = ref.read(authProvider).isAuthenticated;
      final isPublicRoute = _clientPublicRoutes.contains(location) ||
          location.startsWith('/client/onboarding') ||
          location.startsWith('/client/legal');

      if (!isAuthenticated) {
        if (location == '/client/onboarding/join') {
          final rawCode = _extractJoinCode(state);
          if (rawCode != null && rawCode.isNotEmpty) {
            ref.read(pendingJoinCodeProvider.notifier).state = rawCode;
            ref.read(localPreferencesProvider).setPendingJoinCode(rawCode);
          }
          // Si le démarrage est encore en cours (lien direct dans la PWA ou le
          // navigateur), on passe par `/splash` pour restaurer l'éventuelle
          // session client existante avant de demander une connexion.
          if (ref.read(appStartupProvider).isLoading) {
            return '/splash';
          }
          return '/client/auth';
        }
        return isPublicRoute ? null : '/client/auth';
      }

      // Scan/join/légal restent accessibles une fois connecté : un client
      // authentifié s'en sert pour ajouter une carte, et consulte les CGU
      // depuis les réglages.
      final isAuthOnlyEntryScreen = isPublicRoute &&
          location != '/client/onboarding/scan' &&
          location != '/client/onboarding/join' &&
          !location.startsWith('/client/legal');

      // Déjà connecté : les écrans d'entrée n'ont plus lieu d'être. On laisse
      // passer la réinitialisation de mot de passe, légitime en session.
      if (isAuthOnlyEntryScreen &&
          location != '/client/reset-password' &&
          location != '/client/otp' &&
          location != '/client/forgot-password') {
        return postClientAuthRoute(ref);
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        pageBuilder: (_, __) => _fade(const SplashScreen()),
      ),
      GoRoute(
        path: '/role-select',
        pageBuilder: (_, __) => _slide(const RoleSelectionScreen()),
      ),
      GoRoute(
        path: '/auth/merchant/auth',
        pageBuilder: (_, __) => _slide(const MerchantAuthScreen()),
      ),
      GoRoute(
        path: '/auth/forgot-password',
        pageBuilder: (_, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return _slide(ForgotPasswordScreen(
            initialIdentifier: extra?['identifier'] as String?,
          ));
        },
      ),
      GoRoute(
        path: '/auth/merchant/verify-otp',
        pageBuilder: (_, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return _slide(MerchantVerifyOtpScreen(
            identifier: extra?['identifier'] as String? ?? '',
          ));
        },
      ),
      GoRoute(
        path: '/auth/merchant/reset-password',
        pageBuilder: (_, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return _slide(MerchantResetPasswordScreen(
            identifier: extra?['identifier'] as String? ?? '',
            resetToken: extra?['reset_token'] as String? ?? '',
          ));
        },
      ),
      GoRoute(
        path: '/auth/merchant/step1',
        pageBuilder: (_, __) => _slide(const MerchantStep1Screen()),
      ),
      GoRoute(
        path: '/auth/merchant/location',
        pageBuilder: (_, __) => _slide(const MerchantLocationScreen()),
      ),
      GoRoute(
        path: '/auth/merchant/location/map',
        pageBuilder: (_, state) {
          final extra = state.extra;
          double? lat;
          double? lng;
          if (extra is Map) {
            lat = (extra['latitude'] as num?)?.toDouble();
            lng = (extra['longitude'] as num?)?.toDouble();
          }
          return _slide(MerchantLocationMapScreen(
            initialLatitude: lat,
            initialLongitude: lng,
          ));
        },
      ),
      GoRoute(
        path: '/auth/merchant/step2',
        pageBuilder: (_, __) => _slide(const MerchantStep2Screen()),
      ),
      GoRoute(
        path: '/auth/merchant/step3',
        pageBuilder: (_, __) => _slide(const MerchantStep3Screen()),
      ),
      GoRoute(
        path: '/auth/merchant/review',
        pageBuilder: (_, __) => _slide(const MerchantReviewScreen()),
      ),
      GoRoute(
        path: '/auth/merchant/success',
        pageBuilder: (_, __) => _slide(const QrSuccessScreen()),
      ),
      GoRoute(
        path: '/onboarding/merchant',
        pageBuilder: (_, __) => _slide(const ProfileOnboardingScreen()),
      ),

      // ── Client: onboarding (scan QR pour rejoindre un commerce) ─────────
      GoRoute(
        path: '/client/onboarding',
        builder: (_, __) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/client/onboarding/scan',
        builder: (_, __) => const QrScanScreen(),
      ),
      GoRoute(
        path: '/client/onboarding/join',
        builder: (_, state) {
          return JoinRestaurantScreen(scannedCode: _extractJoinCode(state));
        },
      ),

      // ── Client: auth ──────────────────────────────────────────────────
      GoRoute(
        path: '/client/auth',
        builder: (_, __) => const AuthScreen(),
      ),
      GoRoute(
        path: '/client/login',
        builder: (_, __) => const AuthScreen(),
      ),
      GoRoute(
        path: '/client/signup',
        builder: (_, __) => const SignupScreen(),
      ),
      GoRoute(
        path: '/client/otp',
        builder: (_, state) => _buildClientOtpScreen(state),
      ),
      GoRoute(
        path: '/client/create-password',
        builder: (_, __) => const CreatePasswordScreen(),
      ),
      GoRoute(
        path: '/client/forgot-password',
        builder: (_, __) => const client_forgot.ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/client/reset-password',
        builder: (_, state) => _buildClientResetPasswordScreen(state),
      ),
      GoRoute(
        path: '/client/complete-social-profile',
        builder: (_, __) => const CompleteSocialProfileScreen(),
      ),
      GoRoute(
        path: '/client/legal/terms',
        builder: (_, __) => const LegalScreen(document: LegalDocument.terms),
      ),
      GoRoute(
        path: '/client/legal/privacy',
        builder: (_, __) => const LegalScreen(document: LegalDocument.privacy),
      ),

      // ── Client: coquille principale (bottom tab bar) ─────────────────────
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/client/wallet',
              pageBuilder: (_, state) => _clientTabFadePage(state, const WalletDashboardScreen()),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/client/rewards',
              pageBuilder: (_, state) => _clientTabFadePage(
                state,
                RewardsScreen(openRewardId: state.uri.queryParameters['openReward']),
              ),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/client/referral',
              pageBuilder: (_, state) => _clientTabFadePage(state, ReferralScreen(initialCardId: state.uri.queryParameters['cardId'])),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/client/settings',
              pageBuilder: (_, state) =>
                  _clientTabFadePage(state, const client_settings.SettingsScreen()),
            ),
          ]),
        ],
      ),

      GoRoute(
        path: '/client/profile',
        pageBuilder: (_, state) => _clientTabFadePage(state, const ProfileScreen()),
      ),

      // Détail de carte — fondu + agrandissement depuis son point d'ancrage.
      GoRoute(
        path: '/client/card/:id',
        pageBuilder: (_, state) {
          final id = state.pathParameters['id']!;
          return CustomTransitionPage<void>(
            key: state.pageKey,
            child: CardDetailScreen(cardId: id),
            transitionDuration: client_motion.AppMotion.pageDuration,
            reverseTransitionDuration: client_motion.AppMotion.pageReverseDuration,
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              final curved = CurvedAnimation(
                parent: animation,
                curve: client_motion.AppMotion.pageCurve,
                reverseCurve: client_motion.AppMotion.pageReverseCurve,
              );
              return FadeTransition(
                opacity: curved,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.90, end: 1.0).animate(curved),
                  alignment: Alignment.center,
                  child: child,
                ),
              );
            },
          );
        },
      ),

      GoRoute(
        path: '/client/card/:id/rewards',
        pageBuilder: (_, state) {
          final id = state.pathParameters['id']!;
          return _slide(CardUnlockedRewardsScreen(cardId: id));
        },
      ),

      GoRoute(
        path: '/client/card/:id/map',
        builder: (_, state) {
          final extra = state.extra;
          final args = extra is MerchantMapArguments ? extra : null;
          return MerchantMapScreen(
            merchantName: args?.merchantName ?? 'Établissement',
            address: args?.address ?? '',
            latitude: args?.latitude,
            longitude: args?.longitude,
          );
        },
      ),

      GoRoute(
        path: '/client/campaign/:id',
        pageBuilder: (_, state) {
          final extra = state.extra as Map?;
          return _slide(CampaignDetailScreen(
            campaignId: state.pathParameters['id'] ?? '',
            title: extra?['title'] as String? ?? 'Offre',
            body: extra?['body'] as String? ?? '',
            imageUrl: extra?['image_url'] as String?,
            rewardId: extra?['reward_id'] as String?,
            campaignType: extra?['campaign_type'] as String?,
            cardId: extra?['card_id'] as String?,
          ));
        },
      ),

      // Écran surprise récompense de bienvenue
      GoRoute(
        path: '/client/welcome-reward/:cardId',
        pageBuilder: (_, state) {
          final extra = state.extra as Map?;
          return _slide(WelcomeRewardSurpriseScreen(
            cardId: state.pathParameters['cardId'] ?? '',
            referredBy: extra?['referred_by'] as String?,
          ));
        },
      ),

      // Écran de notation (avis)
      GoRoute(
        path: '/client/review/:cardId',
        pageBuilder: (_, state) {
          return _slide(ReviewScreen(
            cardId: state.pathParameters['cardId'] ?? '',
          ));
        },
      ),

      GoRoute(
        path: '/client/profile/edit',
        builder: (_, __) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/client/profile/edit/name',
        builder: (_, __) =>
            const EditFieldScreen(field: ProfileEditableField.fullName),
      ),
      GoRoute(
        path: '/client/profile/edit/email',
        builder: (_, __) =>
            const EditFieldScreen(field: ProfileEditableField.email),
      ),
      GoRoute(
        path: '/client/profile/edit/city',
        builder: (_, __) =>
            const EditFieldScreen(field: ProfileEditableField.city),
      ),
      GoRoute(
        path: '/client/profile/edit/country',
        builder: (_, __) =>
            const EditFieldScreen(field: ProfileEditableField.country),
      ),
      GoRoute(
        path: '/client/profile/edit/birthdate',
        builder: (_, __) => const EditBirthDateScreen(),
      ),
      GoRoute(
        path: '/client/profile/verify-password',
        builder: (_, __) => const VerifyCurrentPasswordScreen(),
      ),
      GoRoute(
        path: '/client/profile/set-new-password',
        builder: (_, state) => SetNewPasswordScreen(
          currentPassword: state.extra is String ? state.extra as String : '',
        ),
      ),
      GoRoute(
        path: '/client/settings/notifications',
        builder: (_, __) => const NotificationsSettingsScreen(),
      ),
      GoRoute(
        path: '/client/settings/language',
        builder: (_, __) => const LanguageSettingsScreen(),
      ),
      GoRoute(
        path: '/client/settings/appearance',
        builder: (_, __) => const AppearanceSettingsScreen(),
      ),
      GoRoute(
        path: '/client/settings/help',
        builder: (_, __) => const HelpCenterScreen(),
      ),
      GoRoute(
        path: '/client/settings/about',
        builder: (_, __) => const AboutScreen(),
      ),
      GoRoute(
        path: '/client/notifications',
        builder: (_, __) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/client/support/contact',
        builder: (_, __) => const ContactScreen(),
      ),
      GoRoute(
        path: '/client/support/report-bug',
        builder: (_, __) => const ReportBugScreen(),
      ),

      // Recherche du Wallet — glisse depuis le bas.
      GoRoute(
        path: '/client/wallet/search',
        pageBuilder: (_, state) {
          return CustomTransitionPage<void>(
            key: state.pageKey,
            child: const WalletSearchScreen(),
            transitionDuration: client_motion.AppMotion.pageDuration,
            reverseTransitionDuration: client_motion.AppMotion.pageReverseDuration,
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              final curved = CurvedAnimation(parent: animation, curve: client_motion.AppMotion.pageCurve);
              return FadeTransition(
                opacity: curved,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.06),
                    end: Offset.zero,
                  ).animate(curved),
                  child: child,
                ),
              );
            },
          );
        },
      ),

      // Merchant shell
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => MerchantShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/merchant/clients',
              pageBuilder: (_, __) => _fade(const ClientsScreen()),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/merchant/stats',
              pageBuilder: (_, __) => _fade(const DashboardScreen()),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/merchant',
              pageBuilder: (_, __) => _fade(const ValidateScreen()),
            ),
            GoRoute(
              path: '/merchant/validate',
              redirect: (_, __) => '/merchant',
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/merchant/sms',
              pageBuilder: (_, __) => _fade(const SmsCampaignScreen()),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/merchant/more',
              pageBuilder: (_, __) => _fade(const MoreScreen()),
            ),
          ]),
        ],
      ),

      // --- Routes that hide the bottom navigation bar ---
      // These are defined at the top level so they are naturally pushed on the root navigator.
      GoRoute(
        path: '/merchant/offline',
        pageBuilder: (_, __) => _slide(const MerchantOfflineScreen()),
      ),
      GoRoute(
        path: '/merchant/clients/:id',
        pageBuilder: (_, s) => _slide(
          ClientDetailScreen(clientId: s.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/merchant/sms/conversation',
        pageBuilder: (_, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return _slide(SmsConversationScreen(
            clientName: extra?['clientName'] as String? ?? 'Client',
            clientPhone: extra?['clientPhone'] as String? ?? '',
            clientInitials: extra?['clientInitials'] as String? ?? 'C',
          ));
        },
      ),
      GoRoute(
        path: '/merchant/sms/campaign/:id',
        pageBuilder: (_, state) => _slide(SmsCampaignDetailScreen(
          campaignId: state.pathParameters['id'] ?? '',
        )),
      ),
      GoRoute(
        path: '/merchant/campaigns/new',
        pageBuilder: (_, state) => _slide(CampaignTypeScreen(
          editingCampaign: state.extra as CampaignModel?,
        )),
        routes: [
          GoRoute(
            path: 'content',
            pageBuilder: (_, state) => _slide(CampaignContentScreen(
              editingCampaign: state.extra as CampaignModel?,
            )),
          ),
          GoRoute(
            path: 'recipients',
            pageBuilder: (_, state) => _slide(CampaignRecipientsScreen(
              editingCampaign: state.extra as CampaignModel?,
            )),
          ),
          GoRoute(
            path: 'summary',
            pageBuilder: (_, state) => _slide(CampaignSummaryScreen(
              editingCampaign: state.extra as CampaignModel?,
            )),
          ),
        ],
      ),
      // Legacy SMS wizard routes kept for backward compatibility
      GoRoute(
        path: '/merchant/sms/new',
        pageBuilder: (_, state) => _slide(CampaignTypeScreen(
          editingCampaign: state.extra as CampaignModel?,
        )),
        routes: [
          GoRoute(
            path: 'message',
            pageBuilder: (_, state) => _slide(SmsCampaignComposeScreen(
              editingCampaign: state.extra as CampaignModel?,
            )),
          ),
        ],
      ),
      GoRoute(
        path: '/merchant/more/programme',
        pageBuilder: (_, __) => _slide(const ProgrammeScreen()),
        routes: [
          GoRoute(
            path: 'tiers',
            pageBuilder: (_, __) => _slide(const ProgrammeTiersScreen()),
          ),
          GoRoute(
            path: 'rules',
            pageBuilder: (_, __) => _slide(const ProgrammeRulesScreen()),
          ),
          GoRoute(
            path: 'design',
            pageBuilder: (_, __) => _slide(const ProgrammeDesignScreen()),
          ),
          GoRoute(
            path: 'cashback',
            pageBuilder: (_, __) => _slide(const CashbackSettingsScreen()),
          ),
        ],
      ),
      GoRoute(
        path: '/merchant/more/profile',
        pageBuilder: (_, __) => _slide(const merchant_profile.ProfileScreen()),
      ),
      GoRoute(
        path: '/merchant/more/notifications',
        pageBuilder: (_, __) => _slide(const merchant_notifs.NotificationsScreen()),
      ),
      GoRoute(
        path: '/merchant/more/preferences',
        pageBuilder: (_, __) => _slide(const PreferencesScreen()),
      ),
      GoRoute(
        path: '/merchant/more/team',
        pageBuilder: (_, __) => _slide(const TeamScreen()),
      ),
      GoRoute(
        path: '/merchant/more/language',
        pageBuilder: (_, __) => _slide(const LanguageThemeScreen()),
      ),
      GoRoute(
        path: '/merchant/more/hours',
        pageBuilder: (_, __) => _slide(const OpeningHoursScreen()),
      ),
      GoRoute(
        path: '/merchant/more/socials',
        pageBuilder: (_, __) => _slide(const SocialsScreen()),
      ),
      GoRoute(
        path: '/merchant/more/change-password',
        pageBuilder: (_, __) => _slide(const ChangePasswordScreen()),
      ),
      GoRoute(
        path: '/merchant/more/birthday-reward',
        pageBuilder: (_, __) => _slide(const BirthdayRewardScreen()),
      ),
      GoRoute(
        path: '/merchant/more/referral-reward',
        pageBuilder: (_, __) => _slide(const ReferralRewardScreen()),
      ),
      GoRoute(
        path: '/merchant/more/welcome-reward',
        pageBuilder: (_, __) => _slide(const WelcomeRewardScreen()),
      ),
      GoRoute(
        path: '/merchant/more/proximity-notification',
        pageBuilder: (_, __) => _slide(const ProximityNotificationScreen()),
      ),
      GoRoute(
        path: '/merchant/more/referrals',
        pageBuilder: (_, __) => _slide(const ReferralsScreen()),
      ),
      GoRoute(
        path: '/merchant/more/reviews',
        pageBuilder: (_, __) => _slide(const ReviewsScreen()),
      ),
      GoRoute(
        path: '/merchant/more/account',
        pageBuilder: (_, __) => _slide(const AccountCategoryScreen()),
        routes: [
          GoRoute(
            path: 'vitrine',
            pageBuilder: (_, __) => _slide(const VitrineScreen()),
          ),
          GoRoute(
            path: 'qrcode',
            pageBuilder: (_, __) => _slide(const QrCodeScreen()),
          ),
        ],
      ),
      GoRoute(
        path: '/merchant/more/subscription',
        pageBuilder: (_, __) => _slide(const SubscriptionScreen()),
        routes: [
          GoRoute(
            path: 'plan',
            pageBuilder: (_, __) => _slide(const SubscriptionScreen()),
          ),
          GoRoute(
            path: 'team',
            pageBuilder: (_, __) => _slide(const TeamScreen()),
          ),
        ],
      ),
      GoRoute(
        path: '/merchant/qrcode',
        pageBuilder: (_, __) => _fade(const QrCodeScreen()),
      ),
      GoRoute(
        path: '/qr-admin/login',
        pageBuilder: (_, __) => _fade(const QrAdminLoginScreen()),
      ),
      GoRoute(
        path: '/qr-admin',
        pageBuilder: (_, __) => _slide(const QrAdminShellScreen()),
      ),
      GoRoute(
        path: '/q/:code',
        pageBuilder: (_, state) {
          final code = state.pathParameters['code'] ?? '';
          return _fade(QrRedirectScreen(code: code));
        },
      ),

    ],
  );
}

CustomTransitionPage<void> _slide(Widget child) {
  return CustomTransitionPage<void>(
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final slideAnimation = Tween<Offset>(
        begin: const Offset(0, 0.08), // Small bottom-to-top slide
        end: Offset.zero,
      ).animate(
        CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
      );
      final fadeAnimation = Tween<double>(
        begin: 0.0,
        end: 1.0,
      ).animate(
        CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
      );
      return FadeTransition(
        opacity: fadeAnimation,
        child: SlideTransition(
          position: slideAnimation,
          child: child,
        ),
      );
    },
    transitionDuration: const Duration(milliseconds: 350),
  );
}

CustomTransitionPage<void> _fade(Widget child) {
  return CustomTransitionPage<void>(
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final fadeAnimation = Tween<double>(
        begin: 0.0,
        end: 1.0,
      ).animate(
        CurvedAnimation(parent: animation, curve: Curves.easeOut),
      );
      final slideAnimation = Tween<Offset>(
        begin: const Offset(0, 0.03), // Subtle upward slide for tab screens
        end: Offset.zero,
      ).animate(
        CurvedAnimation(parent: animation, curve: Curves.easeOut),
      );
      return FadeTransition(
        opacity: fadeAnimation,
        child: SlideTransition(
          position: slideAnimation,
          child: child,
        ),
      );
    },
    transitionDuration: const Duration(milliseconds: 250),
  );
}
