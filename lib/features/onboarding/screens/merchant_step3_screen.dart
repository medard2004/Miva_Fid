import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_cropper/image_cropper.dart';

import '../../../core/api/config/api_constants.dart';
import '../../../core/services/image_upload_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/services/app_notification_service.dart';
import '../providers/onboarding_provider.dart';
import '../widgets/color_palette_picker.dart';
import '../widgets/loyalty_card_preview.dart';
import '../widgets/onboarding_progress_bar.dart';
import '../../client/providers/settings_provider.dart';
import '../../merchant/providers/merchant_auth_provider.dart';

class MerchantStep3Screen extends ConsumerStatefulWidget {
  const MerchantStep3Screen({super.key});

  @override
  ConsumerState<MerchantStep3Screen> createState() => _MerchantStep3ScreenState();
}

class _MerchantStep3ScreenState extends ConsumerState<MerchantStep3Screen> {
  bool _uploadingLogo = false;

  Future<void> _pickLogo() async {
    try {
      final picked = await ImageUploadService.pickAndCropImage(
        context,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        maxWidth: 1024,
        maxHeight: 1024,
      );
      if (!mounted || picked == null) return;

      if (!ref.read(merchantAuthProvider).isAuthenticated) {
        ref
            .read(onboardingNotifierProvider.notifier)
            .setPendingLogoBytes(picked.bytes);
        return;
      }

      setState(() => _uploadingLogo = true);
      final ok = await ref
          .read(merchantAuthProvider.notifier)
          .uploadLogo(picked.bytes);
      if (!mounted) return;
      if (ok) {
        final url = ref.read(merchantAuthProvider).restaurant?.logoUrl ?? '';
        ref.read(onboardingNotifierProvider.notifier).setLogoUrl(url);
      } else {
        AppNotificationService.showError('Impossible d\'envoyer le logo. Réessayez.');
      }
    } on ImageValidationException catch (e) {
      if (mounted) AppNotificationService.showError(e.message);
    } catch (_) {
      if (mounted) {
        AppNotificationService.showError('Impossible d\'envoyer le logo. Réessayez.');
      }
    } finally {
      if (mounted) setState(() => _uploadingLogo = false);
    }
  }

  Future<void> _removeLogo() async {
    if (!ref.read(merchantAuthProvider).isAuthenticated) {
      ref.read(onboardingNotifierProvider.notifier).setPendingLogoBytes(null);
      return;
    }
    setState(() => _uploadingLogo = true);
    final ok = await ref.read(merchantAuthProvider.notifier).deleteLogo();
    if (!mounted) return;
    if (ok) {
      ref.read(onboardingNotifierProvider.notifier).setLogoUrl('');
    } else {
      AppNotificationService.showError('Impossible de retirer le logo. Réessayez.');
    }
    setState(() => _uploadingLogo = false);
  }

  @override
  Widget build(BuildContext context) {
    // Ces ecrans peignent via les tokens statiques d'AppColors,
    // invisibles pour le systeme de dependances de Flutter : observer
    // la luminosite effective est leur seul declencheur de rebuild sur
    // une bascule clair/sombre.
    ref.watch(appBrightnessProvider);
    final state = ref.watch(onboardingNotifierProvider);
    final notifier = ref.read(onboardingNotifierProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            OnboardingProgressBar(
              current: 3,
              total: 4,
              onBack: () => context.go('/auth/merchant/step2'),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(Sp.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: Sp.md),
                    Text(
                      'Personnalisez votre carte',
                      style: AppTextStyles.h1().copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: Sp.lg),
                    const LoyaltyCardPreview(previewStamps: 4),
                    const SizedBox(height: Sp.lg),

                    Center(child: _buildLogoPicker(state)),
                    const SizedBox(height: Sp.lg),

                    Text('Style de la carte', style: AppTextStyles.h3()),
                    const SizedBox(height: Sp.md),

                    Text('Couleur principale', style: AppTextStyles.labelBold()),
                    const SizedBox(height: Sp.sm),
                    ColorPalettePicker(
                      selected: state.colorPrimary,
                      onColorSelected: notifier.setColorPrimary,
                    ),

                    Text('Motif de fond', style: AppTextStyles.labelBold()),
                    const SizedBox(height: Sp.sm),
                    Row(
                      children: [
                        Expanded(
                          child: _buildSegmentButton(
                            label: 'Aucun',
                            isSelected: state.cardDecorationPattern == 'none',
                            onTap: () => notifier.setCardDecorationPattern('none'),
                          ),
                        ),
                        const SizedBox(width: Sp.sm),
                        Expanded(
                          child: _buildSegmentButton(
                            label: 'Traits',
                            isSelected: state.cardDecorationPattern == 'lines',
                            onTap: () => notifier.setCardDecorationPattern('lines'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Sp.xs),
                    Row(
                      children: [
                        Expanded(
                          child: _buildSegmentButton(
                            label: 'Vagues',
                            isSelected: state.cardDecorationPattern == 'waves',
                            onTap: () => notifier.setCardDecorationPattern('waves'),
                          ),
                        ),
                        const SizedBox(width: Sp.sm),
                        Expanded(
                          child: _buildSegmentButton(
                            label: 'Points',
                            isSelected: state.cardDecorationPattern == 'dots',
                            onTap: () => notifier.setCardDecorationPattern('dots'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Sp.lg),

                    if (state.loyaltyMode == 'stamps') ...[
                      Text('Style des tampons', style: AppTextStyles.labelBold()),
                      const SizedBox(height: Sp.sm),
                      Row(
                        children: [
                          Expanded(
                            child: _buildSegmentButton(
                              label: 'Icône',
                              isSelected: state.stampDesignType == 'icon',
                              onTap: () {
                                notifier.setStampDesignType('icon');
                                _showIconPicker(context, notifier, state.stampIcon);
                              },
                            ),
                          ),
                          const SizedBox(width: Sp.xs),
                          Expanded(
                            child: _buildSegmentButton(
                              label: 'Emoji',
                              isSelected: state.stampDesignType == 'emoji',
                              onTap: () {
                                notifier.setStampDesignType('emoji');
                                _showEmojiPicker(context, notifier, state.stampEmoji);
                              },
                            ),
                          ),
                        ],
                      ),
                      if (state.stampDesignType == 'icon' ||
                          state.stampDesignType == 'emoji') ...[
                        const SizedBox(height: Sp.sm),
                        GestureDetector(
                          onTap: () => state.stampDesignType == 'icon'
                              ? _showIconPicker(context, notifier, state.stampIcon)
                              : _showEmojiPicker(context, notifier, state.stampEmoji),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Sp.md,
                              vertical: Sp.sm,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.merchantTint,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                if (state.stampDesignType == 'icon')
                                  Icon(
                                    _stampIconChoices
                                        .firstWhere(
                                          (e) => e.$1 == state.stampIcon,
                                          orElse: () => _stampIconChoices.first,
                                        )
                                        .$2,
                                    color: AppColors.merchant,
                                    size: 18,
                                  )
                                else
                                  Text(state.stampEmoji, style: const TextStyle(fontSize: 18)),
                                const SizedBox(width: Sp.sm),
                                Expanded(
                                  child: Text(
                                    state.stampDesignType == 'icon'
                                        ? 'Icône sélectionnée'
                                        : 'Emoji sélectionné',
                                    style: AppTextStyles.caption().copyWith(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  'Modifier',
                                  style: AppTextStyles.caption().copyWith(
                                    color: AppColors.merchant,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                Sp.md,
                0,
                Sp.md,
                MediaQuery.of(context).padding.bottom + Sp.md,
              ),
              child: AppButton.merchant(
                'Continuer',
                onPressed: () {
                  final auth = ref.read(merchantAuthProvider);
                  if (!auth.isAuthenticated) {
                    context.go('/auth/merchant/auth?mode=signup');
                  } else if (auth.restaurant?.hasLocation ?? false) {
                    context.go('/auth/merchant/review');
                  } else {
                    context.go('/auth/merchant/location');
                  }
                },
                icon: LucideIcons.arrowRight,
                disabled: _uploadingLogo,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoPicker(OnboardingState state) {
    final hasBytes = state.pendingLogoBytes != null && state.pendingLogoBytes!.isNotEmpty;
    final hasLogo = hasBytes || (state.logoUrl != null && state.logoUrl!.isNotEmpty);
    return GestureDetector(
      onTap: _pickLogo,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.merchantTint,
                  border: Border.all(color: AppColors.border, width: 1.5),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(38),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (!hasLogo)
                        const Icon(LucideIcons.store, color: AppColors.merchant, size: 28)
                      else if (hasBytes)
                        Image.memory(
                          state.pendingLogoBytes!,
                          width: 76,
                          height: 76,
                          fit: BoxFit.cover,
                        )
                      else
                        Builder(builder: (_) {
                          final url = ApiConstants.resolveMediaUrl(state.logoUrl);
                          Widget fallback() => const Icon(LucideIcons.store, color: AppColors.merchant, size: 28);
                          if (url.startsWith('http') ||
                              url.startsWith('blob:') ||
                              url.startsWith('data:')) {
                            return Image.network(
                              url,
                              headers: ApiConstants.mediaHeaders(url),
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => fallback(),
                            );
                          }
                          return fallback();
                        }),
                      if (_uploadingLogo)
                        Container(
                          color: Colors.black.withValues(alpha: 0.35),
                          child: const Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.merchant,
                    border: Border.all(color: AppColors.background, width: 2),
                  ),
                  child: const Icon(LucideIcons.pencil, size: 12, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: Sp.xs),
          Text(
            hasLogo ? 'Changer le logo' : 'Ajouter un logo',
            style: AppTextStyles.caption().copyWith(color: AppColors.textSecondary),
          ),
          if (hasLogo) ...[
            const SizedBox(height: 2),
            GestureDetector(
              onTap: _uploadingLogo ? null : _removeLogo,
              child: Text(
                'Retirer',
                style: AppTextStyles.caption().copyWith(
                  color: _uploadingLogo ? AppColors.textSecondary : AppColors.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSegmentButton({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.merchant : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.merchant : AppColors.border,
            width: 1.5,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: AppTextStyles.bodyMd().copyWith(
            color: isSelected ? Colors.white : AppColors.textPrimary,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  static const _stampIconChoices = <(String, IconData)>[
    ('check_rounded', LucideIcons.check),
    ('star_rounded', LucideIcons.star),
    ('favorite_rounded', LucideIcons.heart),
    ('local_cafe_rounded', LucideIcons.coffee),
    ('card_giftcard_rounded', LucideIcons.gift),
    ('auto_awesome_rounded', LucideIcons.sparkles),
    ('emoji_emotions_rounded', LucideIcons.smile),
    ('diamond_rounded', LucideIcons.gem),
  ];

  static const _stampEmojiChoices = <String>[
    '✨', '🎁', '⭐', '❤️', '☕', '🍰', '🔥', '💎',
    '🏆', '👑', '🌟', '💫', '🎉', '🍕', '🍔', '🧋',
  ];

  void _showIconPicker(
    BuildContext context,
    OnboardingNotifier notifier,
    String currentIcon,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(Sp.md),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Choisir une icône', style: AppTextStyles.h3()),
              const SizedBox(height: Sp.md),
              Wrap(
                spacing: Sp.sm,
                runSpacing: Sp.sm,
                children: _stampIconChoices.map((choice) {
                  final (name, icon) = choice;
                  final isSelected = name == currentIcon;
                  return GestureDetector(
                    onTap: () {
                      notifier.setStampIcon(name);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.merchant : AppColors.merchantTint,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        icon,
                        color: isSelected ? Colors.white : AppColors.merchant,
                        size: 24,
                      ),
                    ),
                  );
                }).toList(),
              ),
              SizedBox(height: MediaQuery.of(ctx).padding.bottom + Sp.sm),
            ],
          ),
        ),
      ),
    );
  }

  void _showEmojiPicker(
    BuildContext context,
    OnboardingNotifier notifier,
    String currentEmoji,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(Sp.md),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Choisir un emoji', style: AppTextStyles.h3()),
              const SizedBox(height: Sp.md),
              Wrap(
                spacing: Sp.sm,
                runSpacing: Sp.sm,
                children: _stampEmojiChoices.map((emoji) {
                  final isSelected = emoji == currentEmoji;
                  return GestureDetector(
                    onTap: () {
                      notifier.setStampEmoji(emoji);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.merchantTint : Colors.transparent,
                        border: Border.all(
                          color: isSelected ? AppColors.merchant : AppColors.border,
                          width: 1.5,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(emoji, style: const TextStyle(fontSize: 24)),
                    ),
                  );
                }).toList(),
              ),
              SizedBox(height: MediaQuery.of(ctx).padding.bottom + Sp.sm),
            ],
          ),
        ),
      ),
    );
  }
}
