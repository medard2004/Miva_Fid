import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:toastification/toastification.dart';

import '../../features/client/widgets/components/app_tap_scale.dart';
import '../api/config/api_constants.dart';
import '../notifications/notification_destination.dart';
import '../router/app_router.dart';
import '../router/client_router.dart';
import '../router/merchant_router.dart';
import '../theme/app_colors.dart';
import '../widgets/app_download_section.dart';
import 'pwa_install_service.dart';

/// Types de notifications supportés par [AppNotificationService].
enum AppNotificationType { success, error, warning, info }

/// Service centralisé de notifications in-app basé sur `toastification`
/// avec design Floating Glass (glassmorphisme translucide + flou).
class AppNotificationService {
  AppNotificationService._();

  /// Clé du navigateur actif (liée à `clientNavigatorKey` côté Client,
  /// `merchantNavigatorKey` côté Marchand, ou `rootNavigatorKey` par défaut).
  static GlobalKey<NavigatorState> navigatorKey = rootNavigatorKey;

  static final Map<String, DateTime> _recentlyShown = {};
  static const Duration _dedupWindow = Duration(seconds: 10);

  static String? _lastToastKey;
  static DateTime? _lastToastAt;
  static const Duration _standardDedupWindow = Duration(milliseconds: 1500);

  static bool _merchantInstallActionCompleted = false;
  static DateTime? _lastMerchantInstallPromptAt;
  static const Duration _installPromptCooldown = Duration(seconds: 2);

  /// Configuration globale recommandée pour [ToastificationWrapper].
  static const ToastificationConfig defaultWrapperConfig = ToastificationConfig(
    alignment: Alignment.topCenter,
    itemWidth: 440,
    maxToastLimit: 2,
    animationDuration: Duration(milliseconds: 180),
  );

  static GlobalKey<NavigatorState> get _activeNavigatorKey {
    for (final candidate in [
      navigatorKey,
      clientNavigatorKey,
      merchantNavigatorKey,
      rootNavigatorKey,
    ]) {
      if (candidate.currentState?.overlay != null &&
          candidate.currentContext != null) {
        return candidate;
      }
    }
    return navigatorKey;
  }

  static void _pruneExpiredSeen(DateTime now) {
    _recentlyShown.removeWhere(
      (_, seenAt) => now.difference(seenAt) >= _dedupWindow,
    );
  }

  /// Marque un identifiant comme déjà affiché pendant [_dedupWindow].
  /// Retourne `true` s'il avait déjà été vu récemment.
  static bool markSeen(String? notificationId) {
    if (notificationId == null || notificationId.isEmpty) return false;
    final now = DateTime.now();
    _pruneExpiredSeen(now);
    if (_recentlyShown.containsKey(notificationId)) return true;
    _recentlyShown[notificationId] = now;
    return false;
  }

  static bool hasBeenSeen(String? notificationId) {
    if (notificationId == null || notificationId.isEmpty) return false;
    final now = DateTime.now();
    _pruneExpiredSeen(now);
    return _recentlyShown.containsKey(notificationId);
  }

  static String _contentDedupKey({
    String? title,
    String? body,
    String? restaurantName,
    String? campaignId,
  }) {
    if (campaignId != null && campaignId.isNotEmpty) {
      return 'campaign:$campaignId';
    }
    final t = (title ?? '').trim().toLowerCase();
    final b = (body ?? '').trim().toLowerCase();
    final r = (restaurantName ?? '').trim().toLowerCase();
    return 'content:$r|$t|$b';
  }

  static bool _isDuplicateStandardToast(
    AppNotificationType type,
    String message,
    String? title,
  ) {
    final key = '${type.name}|${title ?? ''}|${message.trim()}';
    final now = DateTime.now();
    if (_lastToastKey == key &&
        _lastToastAt != null &&
        now.difference(_lastToastAt!) < _standardDedupWindow) {
      return true;
    }
    _lastToastKey = key;
    _lastToastAt = now;
    return false;
  }

  /// Ferme toutes les notifications actuellement affichées.
  static void dismissAll({bool delayForAnimation = false}) {
    toastification.dismissAll(delayForAnimation: delayForAnimation);
  }

  /// Affiche une notification de succès (vert, 3 secondes par défaut).
  static void showSuccess(
    String message, {
    BuildContext? context,
    String? title,
    Duration duration = const Duration(seconds: 3),
  }) {
    show(
      message: message,
      type: AppNotificationType.success,
      title: title,
      duration: duration,
      context: context,
    );
  }

  /// Affiche une notification d'erreur (rouge, 4 secondes par défaut).
  static void showError(
    String message, {
    BuildContext? context,
    String? title,
    Duration duration = const Duration(seconds: 4),
  }) {
    show(
      message: message,
      type: AppNotificationType.error,
      title: title,
      duration: duration,
      context: context,
    );
  }

  /// Affiche une notification d'avertissement (orange, 3 secondes par défaut).
  static void showWarning(
    String message, {
    BuildContext? context,
    String? title,
    Duration duration = const Duration(seconds: 3),
  }) {
    show(
      message: message,
      type: AppNotificationType.warning,
      title: title,
      duration: duration,
      context: context,
    );
  }

  /// Affiche une notification informative (bleu, 3 secondes par défaut).
  static void showInfo(
    String message, {
    BuildContext? context,
    String? title,
    Duration duration = const Duration(seconds: 3),
  }) {
    show(
      message: message,
      type: AppNotificationType.info,
      title: title,
      duration: duration,
      context: context,
    );
  }

  /// Affiche une notification Floating Glass générique selon [type].
  static void show({
    required String message,
    AppNotificationType type = AppNotificationType.info,
    String? title,
    Duration? duration,
    BuildContext? context,
    VoidCallback? onTap,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return;
    if (_isDuplicateStandardToast(type, trimmed, title)) return;

    if (type == AppNotificationType.error) {
      // Priorité immédiate aux erreurs : ferme les notifications non critiques
      // en cours sans attendre la fin de leur animation.
      dismissAll(delayForAnimation: false);
    }

    final effectiveDuration = duration ??
        (type == AppNotificationType.error
            ? const Duration(seconds: 4)
            : const Duration(seconds: 3));

    _dispatchCustomToast(
      context: context,
      duration: effectiveDuration,
      builder: (ctx, item) => _FloatingGlassToastCard(
        item: item,
        type: type,
        title: title,
        message: trimmed,
        onTap: onTap,
      ),
    );
  }

  /// Affiche une notification promotionnelle de campagne avec vignette, titre,
  /// logo de l'établissement et navigation au clic.
  static void showCampaign({
    required String title,
    required String body,
    required String campaignId,
    String? imageUrl,
    String? restaurantName,
    String? restaurantLogo,
    String? notificationId,
    Map<String, dynamic>? notificationData,
    Duration duration = const Duration(seconds: 6),
    BuildContext? context,
  }) {
    if (notificationId != null && markSeen(notificationId)) return;
    final contentKey = _contentDedupKey(
      title: title,
      body: body,
      restaurantName: restaurantName,
      campaignId: campaignId,
    );
    if (markSeen(contentKey)) return;

    void handleTap(ToastificationItem item) {
      toastification.dismiss(item);
      final ctx = _activeNavigatorKey.currentContext;
      if (ctx == null) return;
      final destination = resolveNotificationDestination(
        type: notificationData?['type'] as String? ?? 'campaign',
        data: notificationData ??
            {
              'campaign_id': campaignId,
              'image_url': imageUrl,
            },
        title: title,
        body: body,
      );
      navigateToNotificationDestination(ctx, destination);
    }

    _dispatchCustomToast(
      context: context,
      duration: duration,
      builder: (ctx, item) => _FloatingGlassCampaignCard(
        item: item,
        title: title,
        body: body,
        imageUrl: imageUrl,
        restaurantName: restaurantName,
        restaurantLogo: restaurantLogo,
        isWarning: false,
        onTap: () => handleTap(item),
      ),
    );
  }

  /// Affiche une notification d'établissement (tampon, points, récompense,
  /// cashback...) avec logo et navigation au clic.
  static void showEstablishmentNotification({
    required String title,
    required String body,
    String? restaurantName,
    String? restaurantLogo,
    bool isWarning = false,
    Map<String, dynamic>? notificationData,
    Duration duration = const Duration(seconds: 5),
    BuildContext? context,
  }) {
    final contentKey = _contentDedupKey(
      title: title,
      body: body,
      restaurantName: restaurantName,
    );
    if (markSeen(contentKey)) return;

    final displayMessage = body.isNotEmpty ? body : title;

    void handleTap(ToastificationItem item) {
      toastification.dismiss(item);
      final ctx = _activeNavigatorKey.currentContext;
      if (ctx == null || notificationData == null) return;
      final destination = resolveNotificationDestination(
        type: notificationData['type'] as String? ?? '',
        data: notificationData,
        title: title,
        body: body,
      );
      navigateToNotificationDestination(ctx, destination);
    }

    _dispatchCustomToast(
      context: context,
      duration: duration,
      builder: (ctx, item) => _FloatingGlassCampaignCard(
        item: item,
        title: title,
        body: displayMessage,
        restaurantName: restaurantName,
        restaurantLogo: restaurantLogo,
        isWarning: isWarning,
        onTap: notificationData != null
            ? () => handleTap(item)
            : () => toastification.dismiss(item),
      ),
    );
  }

  /// Affiche une notification toast flottante invitant l'utilisateur à
  /// télécharger / installer l'application, avec un bouton d'action direct.
  static void showInstallAppPrompt({
    required Future<void> Function(BuildContext ctx) onInstall,
    String title = 'Télécharger Miva Fid Pro',
    String message = 'Installez l\'application sur votre téléphone pour un accès rapide.',
    String actionLabel = 'Installer',
    Duration duration = const Duration(seconds: 5),
    BuildContext? context,
  }) {
    _dispatchCustomToast(
      context: context,
      duration: duration,
      builder: (ctx, item) => _FloatingGlassInstallToastCard(
        item: item,
        title: title,
        message: message,
        actionLabel: actionLabel,
        onInstall: () async {
          toastification.dismiss(item);
          final navContext = _activeNavigatorKey.currentContext ??
              (ctx.mounted ? ctx : null);
          if (navContext == null) return;
          await onInstall(navContext);
        },
      ),
    );
  }

  /// Notifie le marchand de télécharger/installer l'application si elle n'est
  /// pas encore installée et que l'utilisateur n'a pas encore lancé
  /// l'installation durant cette session.
  static void promptMerchantAppInstallIfNeeded({
    BuildContext? context,
    Duration duration = const Duration(seconds: 5),
  }) {
    if (!kIsWeb || PwaInstallService.isInstalled()) return;
    if (_merchantInstallActionCompleted) return;

    final now = DateTime.now();
    if (_lastMerchantInstallPromptAt != null &&
        now.difference(_lastMerchantInstallPromptAt!) < _installPromptCooldown) {
      return;
    }
    _lastMerchantInstallPromptAt = now;

    showInstallAppPrompt(
      context: context,
      duration: duration,
      onInstall: (navContext) async {
        final startedOrGuided = await AppDownloadSection.triggerInstall(
          navContext,
          target: AppDownloadTarget.merchant,
          currentAppTarget: AppDownloadTarget.merchant,
        );
        if (startedOrGuided) {
          _merchantInstallActionCompleted = true;
        }
      },
    );
  }

  static void _dispatchCustomToast({
    required Duration duration,
    required ToastificationBuilder builder,
    BuildContext? context,
  }) {
    final resolvedContext =
        (context != null && context.mounted) ? context : _activeNavigatorKey.currentContext;
    final resolvedOverlay =
        (context != null && context.mounted)
            ? Navigator.maybeOf(context, rootNavigator: true)?.overlay ??
                Overlay.maybeOf(context, rootOverlay: true)
            : _activeNavigatorKey.currentState?.overlay;

    try {
      toastification.showCustom(
        context: resolvedContext,
        overlayState: resolvedOverlay,
        alignment: Alignment.topCenter,
        autoCloseDuration: duration,
        animationDuration: const Duration(milliseconds: 350),
        animationBuilder: _floatingGlassAnimationBuilder,
        builder: builder,
      );
    } catch (e) {
      debugPrint('[AppNotificationService] Notification ignorée (overlay indisponible): $e');
    }
  }

  static Widget _floatingGlassAnimationBuilder(
    BuildContext context,
    Animation<double> animation,
    Alignment alignment,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, -0.35),
          end: Offset.zero,
        ).animate(curved),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          alignment: Alignment.topCenter,
          child: child,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Palette sémantique selon le type
// ─────────────────────────────────────────────────────────────────────────────

class _NotificationVisuals {
  final Color accentColor;
  final IconData icon;

  const _NotificationVisuals({
    required this.accentColor,
    required this.icon,
  });

  static _NotificationVisuals fromType(AppNotificationType type) {
    return switch (type) {
      AppNotificationType.success => const _NotificationVisuals(
          accentColor: Color(0xFF10B981), // Vert émeraude
          icon: LucideIcons.circleCheck,
        ),
      AppNotificationType.error => const _NotificationVisuals(
          accentColor: Color(0xFFEF4444), // Rouge
          icon: LucideIcons.circleX,
        ),
      AppNotificationType.warning => const _NotificationVisuals(
          accentColor: Color(0xFFF59E0B), // Orange
          icon: LucideIcons.triangleAlert,
        ),
      AppNotificationType.info => const _NotificationVisuals(
          accentColor: Color(0xFF3B82F6), // Bleu
          icon: LucideIcons.info,
        ),
    };
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Widget Floating Glass standard
// ─────────────────────────────────────────────────────────────────────────────

class _FloatingGlassToastCard extends StatelessWidget {
  final ToastificationItem item;
  final AppNotificationType type;
  final String? title;
  final String message;
  final VoidCallback? onTap;

  const _FloatingGlassToastCard({
    required this.item,
    required this.type,
    required this.message,
    this.title,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final visuals = _NotificationVisuals.fromType(type);
    final isDark = Theme.of(context).brightness == Brightness.dark || AppColors.isDark;

    final baseSurface = isDark
        ? Color.lerp(const Color(0xFF121622), visuals.accentColor, 0.08)!
            .withValues(alpha: 0.80)
        : Color.lerp(Colors.white, visuals.accentColor, 0.05)!
            .withValues(alpha: 0.84);

    final borderColor = isDark
        ? visuals.accentColor.withValues(alpha: 0.30)
        : visuals.accentColor.withValues(alpha: 0.25);

    final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final messageColor = isDark
        ? (title != null && title!.isNotEmpty
            ? const Color(0xFFCBD5E1)
            : Colors.white.withValues(alpha: 0.95))
        : (title != null && title!.isNotEmpty
            ? const Color(0xFF475569)
            : const Color(0xFF0F172A));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Material(
        type: MaterialType.transparency,
        child: Dismissible(
          key: ValueKey('floating_glass_${item.id}'),
          direction: DismissDirection.up,
          onDismissed: (_) =>
              toastification.dismiss(item, showRemoveAnimation: false),
          child: GestureDetector(
            onTap: () {
              if (onTap != null) {
                onTap!();
              } else {
                toastification.dismiss(item);
              }
            },
            behavior: HitTestBehavior.opaque,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: visuals.accentColor
                        .withValues(alpha: isDark ? 0.20 : 0.14),
                    blurRadius: 22,
                    spreadRadius: -2,
                    offset: const Offset(0, 8),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: baseSurface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor, width: 1.0),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDark
                            ? [
                                Colors.white.withValues(alpha: 0.08),
                                Colors.white.withValues(alpha: 0.01),
                              ]
                            : [
                                Colors.white.withValues(alpha: 0.65),
                                Colors.white.withValues(alpha: 0.25),
                              ],
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Badge icône glassmorphique colorée
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: visuals.accentColor
                                .withValues(alpha: isDark ? 0.22 : 0.14),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: visuals.accentColor.withValues(alpha: 0.28),
                              width: 1,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            visuals.icon,
                            color: visuals.accentColor,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Contenu texte
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (title != null && title!.isNotEmpty) ...[
                                Text(
                                  title!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: titleColor,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    height: 1.25,
                                  ),
                                ),
                                const SizedBox(height: 2),
                              ],
                              Text(
                                message,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: messageColor,
                                  fontSize: (title != null && title!.isNotEmpty)
                                      ? 12.5
                                      : 13.5,
                                  fontWeight: (title != null && title!.isNotEmpty)
                                      ? FontWeight.w500
                                      : FontWeight.w600,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Bouton de fermeture discret
                        GestureDetector(
                          onTap: () => toastification.dismiss(item),
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              LucideIcons.x,
                              size: 16,
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.55)
                                  : const Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Widget Floating Glass pour campagnes et notifications établissement
// ─────────────────────────────────────────────────────────────────────────────

class _FloatingGlassCampaignCard extends StatelessWidget {
  final ToastificationItem item;
  final String title;
  final String body;
  final String? imageUrl;
  final String? restaurantName;
  final String? restaurantLogo;
  final bool isWarning;
  final VoidCallback onTap;

  const _FloatingGlassCampaignCard({
    required this.item,
    required this.title,
    required this.body,
    required this.onTap,
    this.imageUrl,
    this.restaurantName,
    this.restaurantLogo,
    this.isWarning = false,
  });

  String _extractActionLabel(String rawTitle, String headerName) {
    var cleaned = rawTitle.trim();
    if (cleaned.isEmpty || cleaned.toLowerCase() == headerName.toLowerCase()) {
      return '';
    }
    for (final sep in [' • ', ' — ', ' - ', ' : ']) {
      final prefix = '$headerName$sep';
      if (cleaned.toLowerCase().startsWith(prefix.toLowerCase())) {
        cleaned = cleaned.substring(prefix.length).trim();
        break;
      }
    }
    if (cleaned.toLowerCase() == headerName.toLowerCase()) {
      return '';
    }
    return cleaned;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark || AppColors.isDark;
    final accentColor = isWarning
        ? const Color(0xFFF59E0B) // Warning orange
        : const Color(0xFF3B82F6); // Info/brand blue

    final hasLogo = restaurantLogo != null && restaurantLogo!.isNotEmpty;
    final hasPromoImage =
        imageUrl != null && imageUrl!.isNotEmpty && imageUrl != restaurantLogo;
    final headerName =
        (restaurantName != null && restaurantName!.isNotEmpty)
            ? restaurantName!
            : (title.isNotEmpty ? title : 'Notification');
    final actionLabel = _extractActionLabel(title, headerName);

    final baseSurface = isDark
        ? Color.lerp(const Color(0xFF121622), accentColor, 0.08)!
            .withValues(alpha: 0.82)
        : Color.lerp(Colors.white, accentColor, 0.05)!
            .withValues(alpha: 0.86);

    final borderColor = isDark
        ? accentColor.withValues(alpha: 0.30)
        : accentColor.withValues(alpha: 0.25);

    final fallbackAvatar = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: isDark ? 0.22 : 0.14),
        shape: BoxShape.circle,
        border: Border.all(
          color: accentColor.withValues(alpha: 0.28),
          width: 1,
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        isWarning ? LucideIcons.triangleAlert : LucideIcons.store,
        color: accentColor,
        size: 20,
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Material(
        type: MaterialType.transparency,
        child: Dismissible(
          key: ValueKey('floating_glass_campaign_${item.id}'),
          direction: DismissDirection.up,
          onDismissed: (_) =>
              toastification.dismiss(item, showRemoveAnimation: false),
          child: AppTapScale(
            scaleDown: 0.985,
            onTap: onTap,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: accentColor.withValues(alpha: isDark ? 0.20 : 0.12),
                    blurRadius: 22,
                    spreadRadius: -2,
                    offset: const Offset(0, 8),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: baseSurface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor, width: 1),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (hasLogo)
                          ClipOval(
                            child: CachedNetworkImage(
                              imageUrl: ApiConstants.resolveMediaUrl(restaurantLogo!),
                              httpHeaders: ApiConstants.mediaHeaders(
                                ApiConstants.resolveMediaUrl(restaurantLogo!),
                              ),
                              imageRenderMethodForWeb: ApiConstants.webRenderMethodFor(
                                ApiConstants.resolveMediaUrl(restaurantLogo!),
                              ),
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              placeholder: (_, __) => fallbackAvatar,
                              errorWidget: (_, __, ___) => fallbackAvatar,
                            ),
                          )
                        else
                          fallbackAvatar,
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      headerName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: isDark
                                            ? Colors.white
                                            : const Color(0xFF0F172A),
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                                  if (actionLabel.isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: accentColor.withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          actionLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: accentColor,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                body,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isDark
                                      ? const Color(0xFFCBD5E1)
                                      : const Color(0xFF475569),
                                  fontSize: 12.5,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (hasPromoImage) ...[
                          const SizedBox(width: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: CachedNetworkImage(
                              imageUrl: ApiConstants.resolveMediaUrl(imageUrl!),
                              httpHeaders: ApiConstants.mediaHeaders(
                                ApiConstants.resolveMediaUrl(imageUrl!),
                              ),
                              imageRenderMethodForWeb: ApiConstants.webRenderMethodFor(
                                ApiConstants.resolveMediaUrl(imageUrl!),
                              ),
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => const SizedBox.shrink(),
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () => toastification.dismiss(item),
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              LucideIcons.x,
                              size: 16,
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.55)
                                  : const Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Widget Floating Glass pour incitation à l'installation de l'application
// ─────────────────────────────────────────────────────────────────────────────

class _FloatingGlassInstallToastCard extends StatelessWidget {
  final ToastificationItem item;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onInstall;

  const _FloatingGlassInstallToastCard({
    required this.item,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onInstall,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark || AppColors.isDark;
    const accentColor = AppColors.merchant;

    final baseSurface = isDark
        ? Color.lerp(const Color(0xFF121622), accentColor, 0.12)!
            .withValues(alpha: 0.88)
        : Color.lerp(Colors.white, accentColor, 0.06)!
            .withValues(alpha: 0.90);

    final borderColor = isDark
        ? accentColor.withValues(alpha: 0.38)
        : accentColor.withValues(alpha: 0.28);

    final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final messageColor = isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Material(
        type: MaterialType.transparency,
        child: Dismissible(
          key: ValueKey('floating_glass_install_${item.id}'),
          direction: DismissDirection.up,
          onDismissed: (_) =>
              toastification.dismiss(item, showRemoveAnimation: false),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: accentColor.withValues(alpha: isDark ? 0.24 : 0.15),
                  blurRadius: 22,
                  spreadRadius: -2,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: baseSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor, width: 1.0),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? [
                              Colors.white.withValues(alpha: 0.08),
                              Colors.white.withValues(alpha: 0.01),
                            ]
                          : [
                              Colors.white.withValues(alpha: 0.7),
                              Colors.white.withValues(alpha: 0.3),
                            ],
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: isDark ? 0.24 : 0.14),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: accentColor.withValues(alpha: 0.32),
                            width: 1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          LucideIcons.smartphone,
                          color: accentColor,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: titleColor,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              message,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: messageColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: onInstall,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accentColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          actionLabel,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: () => toastification.dismiss(item),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            LucideIcons.x,
                            size: 16,
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.55)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
