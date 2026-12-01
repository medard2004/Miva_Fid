import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../core/api/config/api_constants.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../providers/onboarding_provider.dart';
import '../utils/card_colors.dart';
import '../utils/commerce_icons.dart';
import 'premium_card_surface.dart';
import 'stamp_grid_widget_preview.dart';

class LoyaltyCardPreview extends ConsumerWidget {
  const LoyaltyCardPreview({
    super.key,
    this.previewStamps = 7,
    this.height = 148,
  });

  final int previewStamps;
  final double? height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(onboardingNotifierProvider);

    final primary = state.colorPrimary;
    final secondary = deriveSecondaryColor(primary);

    final isStampsMode = state.loyaltyMode == 'stamps';
    // For stamps mode, calculate progress based on stampsRequired
    // For points mode, simulate 70% progress in preview
    final totalStamps = state.stampsRequired > 0 ? state.stampsRequired : 10;
    final currentPoints = (totalStamps * 0.7).round();
    final remainingPoints = (totalStamps - currentPoints).clamp(0, totalStamps);
    final double rawProgress = isStampsMode
        ? previewStamps / totalStamps
        : currentPoints / totalStamps;
    final progress = (rawProgress.isNaN || rawProgress.isInfinite)
        ? 0.0
        : rawProgress.clamp(0.0, 1.0);

    // Gradient configuration
    final gradient = state.cardGradientType == 'radial'
        ? RadialGradient(
            colors: [primary, secondary],
            center: Alignment.topLeft,
            radius: 1.2,
          )
        : LinearGradient(
            colors: [primary, secondary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          );

    return PremiumCardSurface(
      height: height,
      gradient: gradient,
      shadowColor: primary,
      child: Stack(
        children: [
          // Pattern Overlay
          if (state.cardDecorationPattern != 'none')
            Positioned.fill(
              child: CustomPaint(
                painter: _CardPatternPainter(
                  pattern: state.cardDecorationPattern,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),

          // Content — même grammaire visuelle que la carte du module
          // client (badge catégorie + nom en serif Cormorant + bloc de
          // données en DM Mono), adaptée à la personnalisation marchand
          // (logo, motif, mode tampons/points en direct). Hauteur et
          // paddings alignés sur la carte compacte du module client
          // (lib/features/client/wallet/widgets/loyalty_card_widget.dart)
          // pour une cohérence visuelle entre les deux parcours.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _CardTopGroup(
                  commerceType: state.commerceType,
                  commerceName: state.commerceName,
                  logoUrl: state.logoUrl,
                  logoBytes: state.pendingLogoBytes,
                  primaryColor: primary,
                ),
                _CardBottomGroup(
                  isStampsMode: isStampsMode,
                  previewStamps: previewStamps,
                  stampsRequired: state.stampsRequired,
                  currentPoints: currentPoints,
                  remainingPoints: remainingPoints,
                  loyaltyMode: state.loyaltyMode,
                  rewardDescription: state.rewardDescription,
                  cashbackPercentage: state.cashbackPercentage,
                  progress: progress,
                  stampDesignType: state.stampDesignType,
                  stampEmoji: state.stampEmoji,
                  stampIcon: state.stampIcon,
                  primaryColor: primary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Badge catégorie (gauche) + logo (droite), puis nom du commerce — même
/// disposition que le haut de la carte du module client.
class _CardTopGroup extends StatelessWidget {
  const _CardTopGroup({
    required this.commerceType,
    required this.commerceName,
    required this.logoUrl,
    this.logoBytes,
    required this.primaryColor,
  });

  final String commerceType;
  final String commerceName;
  final String? logoUrl;
  final Uint8List? logoBytes;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    final hasBytes = logoBytes != null && logoBytes!.isNotEmpty;
    final hasLogo = hasBytes || (logoUrl != null && logoUrl!.isNotEmpty);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: Rd.pill,
                border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(iconForCommerceType(commerceType), size: 10, color: Colors.white),
                  const SizedBox(width: 5),
                  Text(
                    (commerceType.isEmpty ? 'Commerce' : commerceType).toUpperCase(),
                    style: AppTextStyles.mono().copyWith(
                      fontSize: 9,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Spacer(),
            // Logo — fond plein si un vrai logo est fourni, sinon pastille
            // translucide avec l'icône de catégorie.
            if (hasLogo)
              CircleAvatar(
                radius: 13,
                backgroundColor: Colors.white,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Builder(builder: (context) {
                    if (hasBytes) {
                      return Image.memory(
                        logoBytes!,
                        width: 22,
                        height: 22,
                        fit: BoxFit.cover,
                      );
                    }
                    final url = ApiConstants.resolveMediaUrl(logoUrl);
                    Widget fallback() => Icon(
                          iconForCommerceType(commerceType),
                          size: 13,
                          color: primaryColor,
                        );
                    if (url.startsWith('http')) {
                      return CachedNetworkImage(
                        imageUrl: url,
                        httpHeaders: ApiConstants.mediaHeaders(url),
                        imageRenderMethodForWeb:
                            ApiConstants.webRenderMethodFor(url),
                        width: 22,
                        height: 22,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => fallback(),
                        errorWidget: (context, url, error) => fallback(),
                      );
                    }
                    if (kIsWeb) {
                      return Image.network(
                        url,
                        width: 22,
                        height: 22,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => fallback(),
                      );
                    }
                    try {
                      return Image.file(File(url),
                          width: 22, height: 22, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback());
                    } catch (e) {
                      debugPrint('[loyalty_card_preview] Erreur chargement image locale: $e');
                      return fallback();
                    }
                  }),
                ),
              )
            else
              CircleAvatar(
                radius: 13,
                backgroundColor: Colors.white.withValues(alpha: 0.16),
                child: Icon(iconForCommerceType(commerceType), size: 13, color: Colors.white),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          commerceName.isEmpty ? 'Votre Commerce' : commerceName,
          style: AppTextStyles.cardName().copyWith(color: Colors.white, fontSize: 17, height: 1.0),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

/// Bloc mécanique (tampons/points) + barre de progression — bas de la
/// carte, poussé en bas via `MainAxisAlignment.spaceBetween` du parent.
class _CardBottomGroup extends StatelessWidget {
  const _CardBottomGroup({
    required this.isStampsMode,
    required this.previewStamps,
    required this.stampsRequired,
    required this.currentPoints,
    required this.remainingPoints,
    required this.loyaltyMode,
    required this.rewardDescription,
    required this.cashbackPercentage,
    required this.progress,
    required this.stampDesignType,
    required this.stampEmoji,
    required this.stampIcon,
    required this.primaryColor,
  });

  final bool isStampsMode;
  final int previewStamps;
  final int stampsRequired;
  final int currentPoints;
  final int remainingPoints;
  final String loyaltyMode;
  final String rewardDescription;
  final double cashbackPercentage;
  final double progress;
  final String stampDesignType;
  final String stampEmoji;
  final String stampIcon;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isStampsMode) ...[
          Text(
            'TAMPONS',
            style: AppTextStyles.mono().copyWith(
              fontSize: 9,
              color: Colors.white.withValues(alpha: 0.7),
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$previewStamps/$stampsRequired',
            style: AppTextStyles.monoLg().copyWith(color: Colors.white, fontSize: 18),
          ),
          const SizedBox(height: 4),
          StampGridWidgetPreview(
            filled: previewStamps,
            total: stampsRequired,
            stampSize: 15,
            gap: 4,
            designType: stampDesignType,
            emoji: stampEmoji,
            iconName: stampIcon,
            primaryColor: primaryColor,
          ),
        ] else if (loyaltyMode == 'cashback') ...[
          Row(
            children: [
              Icon(LucideIcons.wallet, size: 10, color: Colors.white.withValues(alpha: 0.7)),
              const SizedBox(width: 5),
              Text(
                'CASHBACK',
                style: AppTextStyles.mono().copyWith(
                  fontSize: 9,
                  color: Colors.white.withValues(alpha: 0.7),
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${cashbackPercentage.toStringAsFixed(cashbackPercentage % 1 == 0 ? 0 : 1)}%',
            style: AppTextStyles.monoLg().copyWith(color: Colors.white, fontSize: 18),
          ),
          const SizedBox(height: 2),
          Text(
            'Solde utilisable en réduction, crédité à chaque achat',
            style: AppTextStyles.caption().copyWith(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 10.5,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ] else ...[
          Builder(builder: (context) {
            final isSpend = loyaltyMode == 'spend';
            final mechanicIcon = isSpend ? LucideIcons.shoppingBag : LucideIcons.coins;
            return Row(
              children: [
                Icon(mechanicIcon, size: 10, color: Colors.white.withValues(alpha: 0.7)),
                const SizedBox(width: 5),
                Text(
                  isSpend ? 'ACHATS' : 'POINTS',
                  style: AppTextStyles.mono().copyWith(
                    fontSize: 9,
                    color: Colors.white.withValues(alpha: 0.7),
                    letterSpacing: 1,
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$currentPoints',
                style: AppTextStyles.monoLg().copyWith(color: Colors.white, fontSize: 18),
              ),
              const SizedBox(width: 4),
              Text(
                loyaltyMode == 'spend' ? 'pts' : 'points',
                style: AppTextStyles.mono().copyWith(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 11,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      loyaltyMode == 'spend' ? LucideIcons.shoppingBag : LucideIcons.coins,
                      color: Colors.white,
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Objectif : $stampsRequired pts',
                      style: AppTextStyles.caption().copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Encore $remainingPoints pour : ${rewardDescription.isEmpty ? "votre récompense" : rewardDescription}',
            style: AppTextStyles.caption().copyWith(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 10.5,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        if (loyaltyMode != 'cashback') ...[
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: Rd.pill,
            child: LinearProgressIndicator(
              value: progress.isNaN ? 0.0 : progress.clamp(0.0, 1.0),
              color: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: 0.3),
              minHeight: 3,
            ),
          ),
        ],
      ],
    );
  }
}

// ── Custom painter for card background patterns ──────────────────────────────
class _CardPatternPainter extends CustomPainter {
  const _CardPatternPainter({required this.pattern, required this.color});
  final String pattern;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    if (pattern == 'lines') {
      const step = 24.0;
      for (double i = -size.height; i <= size.width + size.height; i += step) {
        canvas.drawLine(
          Offset(i, 0),
          Offset(i + size.height, size.height),
          paint,
        );
      }
    } else if (pattern == 'waves') {
      const step = 28.0;
      final yStart = (size.height % step) / 2;
      for (double y = yStart; y <= size.height + step; y += step) {
        final path = Path()..moveTo(0, y);
        for (double x = 0; x <= size.width + 16; x += 4) {
          final dy = 4.5 * math.sin(x * 0.045);
          path.lineTo(x, y + dy);
        }
        canvas.drawPath(path, paint);
      }
    } else if (pattern == 'dots') {
      final dotPaint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      const step = 14.0;
      final xOffset = (size.width % step) / 2;
      final yOffset = (size.height % step) / 2;
      for (double x = xOffset; x <= size.width; x += step) {
        for (double y = yOffset; y <= size.height; y += step) {
          canvas.drawCircle(Offset(x, y), 1.0, dotPaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CardPatternPainter oldDelegate) =>
      oldDelegate.pattern != pattern || oldDelegate.color != color;
}
