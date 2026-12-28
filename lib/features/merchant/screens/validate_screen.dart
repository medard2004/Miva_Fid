import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/api/config/api_constants.dart';
import '../../../core/api/core/api_exceptions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/services/app_notification_service.dart';
import '../../../core/widgets/app_dialog.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../../models/loyalty_card_model.dart';
import '../providers/merchant_auth_provider.dart';
import '../providers/merchant_provider.dart';
import '../providers/validate_provider.dart';
import '../widgets/client_card_sheet.dart';
import '../widgets/merchant_notification_bell_button.dart';
import '../widgets/reward_redeem_sheet.dart';
import '../../client/providers/settings_provider.dart';
import '../../../core/constants/reward_qr.dart';
import '../../../core/widgets/offline_action_guard.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/services/offline_sync_service.dart';

class ValidateScreen extends ConsumerStatefulWidget {
  const ValidateScreen({super.key});

  @override
  ConsumerState<ValidateScreen> createState() => _ValidateScreenState();
}

class _ValidateScreenState extends ConsumerState<ValidateScreen> {
  final MobileScannerController _scanCtrl = MobileScannerController();
  bool _processing = false;
  bool _validating = false;
  bool _isCameraActive = false;
  int _selectedTab = 0; // 0: Scanner, 1: Identifiant
  final _identifierCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 600), () {
        if (!mounted) return;
        AppNotificationService.promptMerchantAppInstallIfNeeded(
          context: context,
        );
      });
    });
  }

  @override
  void dispose() {
    _scanCtrl.dispose();
    _identifierCtrl.dispose();
    super.dispose();
  }

  String get _mechanic =>
      ref.read(merchantAuthProvider).restaurant?.loyaltyType ?? 'stamps';

  int get _goal => _resolveGoal();

  int _goalForCard([LoyaltyCardModel? card]) => _resolveGoal(card);

  int _resolveGoal([LoyaltyCardModel? card]) {
    // 1. Si la carte résolue porte déjà son propre objectif explicite
    if (card?.goal != null && card!.goal! > 0) {
      return card.goal!;
    }

    final restaurant = ref.read(merchantAuthProvider).restaurant;
    final config = restaurant?.loyaltyConfig ?? const {};

    // 2. Vérification des paliers (tiers) dans loyaltyConfig
    final rawTiers = config['tiers'];
    if (rawTiers is List && rawTiers.isNotEmpty) {
      final currentStamps = card?.stampsCount ?? 0;
      final sortedGoals = <int>[];
      for (final t in rawTiers) {
        if (t is Map) {
          final g = (t['goal'] as num?)?.toInt();
          if (g != null && g > 0) {
            sortedGoals.add(g);
          }
        }
      }
      sortedGoals.sort();

      if (sortedGoals.isNotEmpty) {
        // Retourne le premier palier supérieur aux tampons actuels, ou le dernier
        for (final g in sortedGoals) {
          if (currentStamps < g) {
            return g;
          }
        }
        return sortedGoals.last;
      }
    }

    // 3. Fallback sur le MerchantModel (stampsRequired) si chargé
    final merchant = ref.read(merchantNotifierProvider).value;
    if (merchant != null && merchant.stampsRequired > 0) {
      return merchant.stampsRequired;
    }

    // 4. Fallback sur la clé racine 'goal' dans loyaltyConfig
    final rootGoal = (config['goal'] as num?)?.toInt();
    if (rootGoal != null && rootGoal > 0) return rootGoal;

    return 10;
  }

  int get _fcfaPerPoint {
    final config =
        ref.read(merchantAuthProvider).restaurant?.loyaltyConfig ?? const {};
    return (config['fcfa_per_point'] as num?)?.toInt() ?? 100;
  }

  double get _cashbackPercentage {
    final config =
        ref.read(merchantAuthProvider).restaurant?.loyaltyConfig ?? const {};
    return (config['cashback_percentage'] as num?)?.toDouble() ?? 0;
  }

  double? get _cashbackRedeemThresholdFcfa {
    final config =
        ref.read(merchantAuthProvider).restaurant?.loyaltyConfig ?? const {};
    return (config['cashback_redeem_threshold_fcfa'] as num?)?.toDouble();
  }

  Future<void> _onQrDetected(BarcodeCapture capture) async {
    if (_processing) return;
    final raw = capture.barcodes.firstOrNull?.rawValue?.trim();
    if (raw == null || raw.isEmpty) {
      AppNotificationService.showError(AppLocalizations.of(context)!.merchantValidateQrInvalid);
      return;
    }
    setState(() => _processing = true);
    try {
      if (raw.startsWith(rewardQrPrefix)) {
        if (!OfflineActionGuard.checkCanPerform(
          context,
          ref,
          message: 'La validation des récompenses nécessite une connexion Internet.',
        )) {
          return;
        }
        await _lookupAndShowRewardSheet(raw.substring(rewardQrPrefix.length));
      } else {
        await _lookupAndShowSheet(raw);
      }
    } finally {
      await Future.delayed(const Duration(milliseconds: 300));
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _lookupAndShowSheet(String code) async {
    final LoyaltyCardModel? card;
    try {
      card =
          await ref.read(validateNotifierProvider.notifier).lookupByCode(code);
    } catch (e) {
      debugPrint('[validate_screen] Erreur lookupByCode: $e');
      if (mounted) {
        AppNotificationService.showError(AppLocalizations.of(context)!.merchantValidateNoCardFound);
      }
      return;
    }

    if (!mounted) return;
    if (card == null) {
      AppNotificationService.showError(
          AppLocalizations.of(context)!.merchantValidateNoCardFound);
      return;
    }
    final resolvedCard = card;

    await AppHaptics.medium();
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ClientCardSheet(
        card: resolvedCard,
        mechanic: _mechanic,
        goal: _goalForCard(resolvedCard),
        fcfaPerPoint: _fcfaPerPoint,
        cashbackPercentage: _cashbackPercentage,
        cashbackRedeemThresholdFcfa: _cashbackRedeemThresholdFcfa,
        onValidate: (amount) => _validateStamp(resolvedCard, amount),
        onRedeemCashback: (purchaseAmount, redeemAmount) => _redeemCashback(
          resolvedCard,
          purchaseAmount: purchaseAmount,
          redeemAmount: redeemAmount,
        ),
      ),
    );
  }

  Future<void> _lookupAndShowRewardSheet(String token) async {
    final MerchantReward? reward;
    try {
      reward = await ref
          .read(validateNotifierProvider.notifier)
          .lookupReward(token);
    } on NetworkException {
      if (mounted) {
        AppNotificationService.showError(AppLocalizations.of(context)!.merchantValidateNetworkError);
      }
      return;
    } catch (e) {
      debugPrint('[validate_screen] Erreur lookupReward: $e');
      if (mounted) {
        AppNotificationService.showError(AppLocalizations.of(context)!.errUnexpected);
      }
      return;
    }

    if (!mounted) return;
    if (reward == null) {
      AppNotificationService.showError(
          AppLocalizations.of(context)!.merchantValidateNoRewardFound);
      return;
    }
    final resolvedReward = reward;

    await AppHaptics.medium();
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RewardRedeemSheet(
        reward: resolvedReward,
        onRedeem: () => _confirmRewardRedeem(resolvedReward),
        onCancel: (reason) => _confirmRewardCancel(resolvedReward.id, reason: reason),
      ),
    );
  }

  Future<void> _confirmRewardRedeem(MerchantReward reward) async {
    if (!OfflineActionGuard.checkCanPerform(
      context,
      ref,
      message: 'Connexion Internet requise pour valider une récompense.',
    )) {
      return;
    }
    final sheetNavigator = Navigator.of(context);
    try {
      await ref
          .read(validateNotifierProvider.notifier)
          .redeemReward(reward.id, token: reward.token ?? '');
      if (!mounted) return;
      sheetNavigator.pop();
      await AppHaptics.heavy();
      if (mounted) {
        AppNotificationService.showSuccess(AppLocalizations.of(context)!.merchantValidateRewardSuccess);
      }
    } on ValidationException catch (e) {
      if (!mounted) return;
      sheetNavigator.pop();
      AppNotificationService.showError(e.message);
    } on ServerException catch (e) {
      if (!mounted) return;
      sheetNavigator.pop();
      AppNotificationService.showError(
        e.statusCode == 409 ? e.message : 'Échec de la validation. Réessayez.',
      );
    } on NetworkException {
      if (!mounted) return;
      sheetNavigator.pop();
      AppNotificationService.showError('Connexion impossible. Vérifiez votre réseau.');
    } catch (e) {
      debugPrint('[validate_screen] Erreur validation récompense: $e');
      if (!mounted) return;
      sheetNavigator.pop();
      AppNotificationService.showError('Échec de la validation. Réessayez.');
    }
  }

  Future<void> _confirmRewardCancel(String rewardId, {String? reason}) async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Annuler cette récompense ?',
      message:
          'Le client ne pourra plus utiliser cette récompense. Action tracée dans l\'historique.',
      confirmLabel: 'Annuler la récompense',
      destructive: true,
    );
    if (!confirmed) return;
    if (!mounted) return;
    final sheetNavigator = Navigator.of(context);
    try {
      await ref
          .read(validateNotifierProvider.notifier)
          .cancelReward(rewardId, reason: reason);
      if (!mounted) return;
      sheetNavigator.pop();
      if (mounted) {
        AppNotificationService.showSuccess('Récompense annulée.');
      }
    } on ValidationException catch (e) {
      if (!mounted) return;
      sheetNavigator.pop();
      AppNotificationService.showError(e.message);
    } on ServerException catch (e) {
      if (!mounted) return;
      sheetNavigator.pop();
      AppNotificationService.showError(
        e.statusCode == 409 ? e.message : 'Échec de l\'annulation. Réessayez.',
      );
    } on NetworkException {
      if (!mounted) return;
      sheetNavigator.pop();
      AppNotificationService.showError('Connexion impossible. Vérifiez votre réseau.');
    } catch (e) {
      debugPrint('[validate_screen] Erreur annulation récompense: $e');
      if (!mounted) return;
      sheetNavigator.pop();
      AppNotificationService.showError('Échec de l\'annulation. Réessayez.');
    }
  }

  void _openValidationSuccessOverlay({
    required String clientName,
    required int stampCount,
    required int pointsEarned,
    required bool rewardUnlocked,
    double? cashbackEarned,
    bool isOfflineSaved = false,
    int? goal,
  }) {
    final effectiveGoal = (goal != null && goal > 0) ? goal : _goal;
    context.push(
      Uri(
        path: '/merchant/validate/success',
        queryParameters: {
          'clientName': clientName,
          'mechanic': _mechanic,
          'stampCount': stampCount.toString(),
          'goal': effectiveGoal.toString(),
          'pointsEarned': pointsEarned.toString(),
          'rewardUnlocked': rewardUnlocked.toString(),
          if (cashbackEarned != null) 'cashbackEarned': cashbackEarned.toString(),
          'isOfflineSaved': isOfflineSaved.toString(),
        },
      ).toString(),
    );
  }

  Future<void> _validateStamp(LoyaltyCardModel card, [double? amount]) async {
    if (_validating) return;
    _validating = true;
    try {
      await _validateStampInternal(card, amount);
    } finally {
      _validating = false;
    }
  }

  Future<void> _validateStampInternal(LoyaltyCardModel card, [double? amount]) async {
    final sheetNavigator = Navigator.of(context);
    final cardGoal = _goalForCard(card);

    final isOffline = ref.read(isOfflineProvider);
    if (isOffline) {
      sheetNavigator.pop();
      await AppHaptics.medium();

      await ref.read(offlineSyncProvider.notifier).queueStampAction(
            cardId: card.id,
            amountFcfa: amount,
            clientName: card.client?.name,
            currentStamps: card.stampsCount,
            goal: cardGoal,
          );

      if (!mounted) return;
      _openValidationSuccessOverlay(
        clientName: card.client?.name ?? AppLocalizations.of(context)!.merchantValidateDefaultClientName,
        stampCount: card.stampsCount + 1,
        pointsEarned: 1,
        rewardUnlocked: (card.stampsCount + 1) >= cardGoal,
        isOfflineSaved: true,
        goal: cardGoal,
      );
      return;
    }

    try {
      final outcome = await ref
          .read(validateNotifierProvider.notifier)
          .addStamp(card.id, amountFcfa: amount);
      if (!mounted) return;
      sheetNavigator.pop();
      await AppHaptics.medium();
      if (!mounted) return;

      _openValidationSuccessOverlay(
        clientName: card.client?.name ?? AppLocalizations.of(context)!.merchantValidateDefaultClientName,
        stampCount: outcome.stampsCurrent,
        pointsEarned: outcome.pointsEarned,
        rewardUnlocked: outcome.rewardUnlocked,
        cashbackEarned: outcome.cashbackEarned,
        goal: cardGoal,
      );
    } on ValidationException catch (e) {
      if (!mounted) return;
      sheetNavigator.pop();
      AppNotificationService.showError(e.message);
    } on ServerException catch (e) {
      if (!mounted) return;
      sheetNavigator.pop();
      AppNotificationService.showError(
        e.statusCode == 409 ? e.message : AppLocalizations.of(context)!.merchantValidateFailedRetry,
      );
    } on NetworkException {
      // Perte de connexion inopinée : enregistrement hors ligne automatique
      if (!mounted) return;
      sheetNavigator.pop();
      await AppHaptics.medium();

      await ref.read(offlineSyncProvider.notifier).queueStampAction(
            cardId: card.id,
            amountFcfa: amount,
            clientName: card.client?.name,
            currentStamps: card.stampsCount,
            goal: cardGoal,
          );

      if (!mounted) return;
      _openValidationSuccessOverlay(
        clientName: card.client?.name ?? AppLocalizations.of(context)!.merchantValidateDefaultClientName,
        stampCount: card.stampsCount + 1,
        pointsEarned: 1,
        rewardUnlocked: (card.stampsCount + 1) >= cardGoal,
        isOfflineSaved: true,
        goal: cardGoal,
      );
    } catch (e) {
      debugPrint('[validate_screen] Erreur validation stamp: $e');
      if (!mounted) return;
      sheetNavigator.pop();
      AppNotificationService.showError(AppLocalizations.of(context)!.merchantValidateFailedRetry);
    }
  }

  Future<void> _redeemCashback(
    LoyaltyCardModel card, {
    required double purchaseAmount,
    required double redeemAmount,
  }) async {
    if (_validating) return;
    _validating = true;
    try {
      await _redeemCashbackInternal(
        card,
        purchaseAmount: purchaseAmount,
        redeemAmount: redeemAmount,
      );
    } finally {
      _validating = false;
    }
  }

  Future<void> _redeemCashbackInternal(
    LoyaltyCardModel card, {
    required double purchaseAmount,
    required double redeemAmount,
  }) async {
    final sheetNavigator = Navigator.of(context);
    try {
      final outcome = await ref
          .read(validateNotifierProvider.notifier)
          .redeemCashback(
            card.id,
            amountFcfa: purchaseAmount,
            redeemAmountFcfa: redeemAmount,
          );
      if (!mounted) return;
      sheetNavigator.pop();
      await AppHaptics.medium();
      if (!mounted) return;
      AppNotificationService.showSuccess(outcome.message);
    } on ValidationException catch (e) {
      if (!mounted) return;
      sheetNavigator.pop();
      AppNotificationService.showError(e.message);
    } on ServerException catch (e) {
      if (!mounted) return;
      sheetNavigator.pop();
      AppNotificationService.showError(
        e.statusCode == 409 ? e.message : AppLocalizations.of(context)!.merchantValidateFailedRetry,
      );
    } on NetworkException {
      if (!mounted) return;
      sheetNavigator.pop();
      AppNotificationService.showError(AppLocalizations.of(context)!.merchantValidateNetworkError);
    } catch (e) {
      debugPrint('[validate_screen] Erreur redeemCashback: $e');
      if (!mounted) return;
      sheetNavigator.pop();
      AppNotificationService.showError(AppLocalizations.of(context)!.merchantValidateFailedRetry);
    }
  }

  Future<void> _searchClientByIdentifier() async {
    final query = _identifierCtrl.text.trim();
    if (query.isEmpty) return;
    await _lookupAndShowSheet(query);
  }

  Future<void> _signOut() async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Se déconnecter ?',
      message: 'Vous devrez vous reconnecter pour accéder à votre espace marchand.',
      confirmLabel: 'Se déconnecter',
      destructive: true,
    );
    if (!confirmed) return;
    await ref.read(merchantAuthProvider.notifier).signOut();
    if (mounted) context.go('/auth/merchant/auth');
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appBrightnessProvider);
    final isAdmin = ref.watch(isAdminProvider);
    final restaurant = ref.watch(merchantAuthProvider).restaurant;
    final merchantName = restaurant?.name ?? 'Mon Commerce';
    final staffName = restaurant?.staffName;
    final rawLogoUrl = restaurant?.logoUrl?.trim() ??
        (restaurant?.loyaltyConfig['logo_url'] as String?)?.trim();
    final hasLogo = rawLogoUrl != null && rawLogoUrl.isNotEmpty;
    final t = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'merchant_qr_fab',
        onPressed: () => context.push('/merchant/more/qr-code'),
        backgroundColor: const Color(0xFF5B50EC),
        elevation: 4,
        icon: const Icon(LucideIcons.qrCode, color: Colors.white, size: 20),
        label: const Text(
          'Mon QR Code',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 13,
            letterSpacing: 0.2,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // ── TOP APP BAR (PROFESSIONAL MERCHANT HEADER) ───────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: [
                  // Merchant identity (logo + name) on the left
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.border.withValues(alpha: 0.8),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(11),
                            child: hasLogo
                                ? CachedNetworkImage(
                                    imageUrl: ApiConstants.resolveMediaUrl(rawLogoUrl),
                                    httpHeaders: ApiConstants.mediaHeaders(
                                        ApiConstants.resolveMediaUrl(rawLogoUrl)),
                                    imageRenderMethodForWeb: ApiConstants.webRenderMethodFor(
                                        ApiConstants.resolveMediaUrl(rawLogoUrl)),
                                    width: 40,
                                    height: 40,
                                    fit: BoxFit.cover,
                                    placeholder: (_, __) => Container(color: AppColors.surface),
                                    errorWidget: (_, __, ___) => Center(
                                      child: Icon(
                                        LucideIcons.store,
                                        color: AppColors.textPrimary,
                                        size: 20,
                                      ),
                                    ),
                                  )
                                : Center(
                                    child: Icon(
                                      LucideIcons.store,
                                      color: AppColors.textPrimary,
                                      size: 20,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            merchantName,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 8),

                  // Actions on the right
                  // 1. Quick QR button (matching notification button surface & border)
                  InkWell(
                    onTap: () => context.go('/merchant/qrcode'),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.qrCode,
                            size: 16,
                            color: AppColors.textPrimary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Mon QR',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 2. Notifications if Admin
                  if (isAdmin) ...[
                    const SizedBox(width: 8),
                    const MerchantNotificationBellButton(size: 36),
                  ],

                  // 3. User menu if Operator
                  if (!isAdmin) ...[
                    const SizedBox(width: 8),
                    PopupMenuButton<String>(
                      icon: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Icon(
                          LucideIcons.user,
                          size: 17,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      onSelected: (value) {
                        switch (value) {
                          case 'change-password':
                            context.go('/merchant/more/change-password');
                            break;
                          case 'sign-out':
                            _signOut();
                            break;
                        }
                      },
                      itemBuilder: (context) => [
                        if (staffName != null && staffName.isNotEmpty)
                          PopupMenuItem<String>(
                            enabled: false,
                            child: Row(
                              children: [
                                const Icon(LucideIcons.badgeCheck, size: 16, color: AppColors.merchant),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    staffName,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (!(restaurant?.isOAuthUser ?? false))
                          PopupMenuItem<String>(
                            value: 'change-password',
                            child: Row(
                              children: [
                                Icon(LucideIcons.keyRound, size: 16, color: AppColors.textSecondary),
                                const SizedBox(width: 8),
                                const Text('Changer mon mot de passe'),
                              ],
                            ),
                          ),
                        const PopupMenuItem<String>(
                          value: 'sign-out',
                          child: Row(
                            children: [
                              Icon(LucideIcons.logOut, size: 16, color: AppColors.danger),
                              SizedBox(width: 8),
                              Text('Se déconnecter', style: TextStyle(color: AppColors.danger)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // ── SEGMENTED TAB SWITCHER ───────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedTab = 0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _selectedTab == 0
                                ? AppColors.surface
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: _selectedTab == 0
                                ? Border.all(color: AppColors.border)
                                : null,
                            boxShadow: _selectedTab == 0
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.04),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                LucideIcons.qrCode,
                                size: 16,
                                color: _selectedTab == 0
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                t.merchantValidateTabScanner,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: _selectedTab == 0
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: _selectedTab == 0
                                      ? AppColors.textPrimary
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedTab = 1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _selectedTab == 1
                                ? AppColors.surface
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: _selectedTab == 1
                                ? Border.all(color: AppColors.border)
                                : null,
                            boxShadow: _selectedTab == 1
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.04),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                LucideIcons.hash,
                                size: 16,
                                color: _selectedTab == 1
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                t.merchantValidateTabPhone,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: _selectedTab == 1
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: _selectedTab == 1
                                      ? AppColors.textPrimary
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── TAB VIEW CONTENT ─────────────────────────────────────────
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: _selectedTab == 0
                    ? _buildScannerContent(t)
                    : _buildManualIdentifierContent(t),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScannerContent(AppLocalizations t) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Cadre de scan — panneau sombre façon viseur d'appareil photo en
          // mode sombre ; en clair, un panneau clair pour que la page reste
          // cohérente avec le thème plutôt qu'un bloc noir fixe qui rendait
          // les deux modes indiscernables l'un de l'autre.
          Container(
            width: double.infinity,
            height: 310,
            decoration: BoxDecoration(
              color: AppColors.isDark ? const Color(0xFF0F172A) : AppColors.background,
              borderRadius: BorderRadius.circular(20),
              border: AppColors.isDark ? null : Border.all(color: AppColors.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Camera when active
                  if (_isCameraActive)
                    Positioned.fill(
                      child: MobileScanner(
                        controller: _scanCtrl,
                        onDetect: _onQrDetected,
                      ),
                    ),

                  // Overlay brackets and guidelines
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _ScannerOverlayPainter(
                        bracketColor: const Color(0xFF6366F1),
                        dashedBorderColor: const Color(0xFF6366F1).withValues(alpha: 0.4),
                      ),
                    ),
                  ),

                  // Central instruction text (only when inactive or as overlay)
                  if (!_isCameraActive)
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 60),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Text(
                            t.merchantValidateScanInstruction,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Action Button: Activer la caméra
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () {
                setState(() => _isCameraActive = !_isCameraActive);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: Icon(
                _isCameraActive ? LucideIcons.cameraOff : LucideIcons.zap,
                size: 18,
                color: Colors.white,
              ),
              label: Text(
                _isCameraActive ? t.merchantValidateDisableCamera : t.merchantValidateEnableCamera,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManualIdentifierContent(AppLocalizations t) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primaryTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(LucideIcons.userCheck, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Saisie manuelle client',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Recherchez par téléphone ou code client',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border, width: 1.2),
            ),
            child: TextField(
              controller: _identifierCtrl,
              keyboardType: TextInputType.text,
              textCapitalization: TextCapitalization.characters,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                letterSpacing: 0.3,
              ),
              decoration: InputDecoration(
                hintText: 'Ex : +228 90 12 34 56 ou CODE',
                hintStyle: TextStyle(
                  color: AppColors.textSecondary.withValues(alpha: 0.7),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                ),
                prefixIcon: const Icon(
                  LucideIcons.phone,
                  color: AppColors.primary,
                  size: 19,
                ),
                suffixIcon: _identifierCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(LucideIcons.circleX, size: 16),
                        onPressed: () {
                          _identifierCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _searchClientByIdentifier(),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _identifierCtrl.text.trim().isNotEmpty
                  ? _searchClientByIdentifier
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.4),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(LucideIcons.search, size: 18, color: Colors.white),
              label: Text(
                t.merchantValidateSearchButton,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScannerOverlayPainter extends CustomPainter {
  const _ScannerOverlayPainter({
    required this.bracketColor,
    required this.dashedBorderColor,
  });

  final Color bracketColor;
  final Color dashedBorderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final bracketPaint = Paint()
      ..color = bracketColor
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const double inset = 24.0;
    const double length = 26.0;
    final rect = Rect.fromLTWH(
      inset,
      inset,
      size.width - (inset * 2),
      size.height - (inset * 2),
    );

    // 4 Corner Brackets
    // Top-Left
    canvas.drawLine(Offset(rect.left, rect.top + length), Offset(rect.left, rect.top), bracketPaint);
    canvas.drawLine(Offset(rect.left, rect.top), Offset(rect.left + length, rect.top), bracketPaint);

    // Top-Right
    canvas.drawLine(Offset(rect.right - length, rect.top), Offset(rect.right, rect.top), bracketPaint);
    canvas.drawLine(Offset(rect.right, rect.top), Offset(rect.right, rect.top + length), bracketPaint);

    // Bottom-Left
    canvas.drawLine(Offset(rect.left, rect.bottom - length), Offset(rect.left, rect.bottom), bracketPaint);
    canvas.drawLine(Offset(rect.left, rect.bottom), Offset(rect.left + length, rect.bottom), bracketPaint);

    // Bottom-Right
    canvas.drawLine(Offset(rect.right - length, rect.bottom), Offset(rect.right, rect.bottom), bracketPaint);
    canvas.drawLine(Offset(rect.right, rect.bottom), Offset(rect.right, rect.bottom - length), bracketPaint);

    // Center Focus Brackets
    final center = Offset(size.width / 2, size.height / 2 - 10);
    const centerSize = 22.0;
    final centerRect = Rect.fromCenter(center: center, width: centerSize * 2, height: centerSize * 2);
    const centerLength = 10.0;

    final centerPaint = Paint()
      ..color = bracketColor
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Center TL
    canvas.drawLine(Offset(centerRect.left, centerRect.top + centerLength), Offset(centerRect.left, centerRect.top), centerPaint);
    canvas.drawLine(Offset(centerRect.left, centerRect.top), Offset(centerRect.left + centerLength, centerRect.top), centerPaint);
    // Center TR
    canvas.drawLine(Offset(centerRect.right - centerLength, centerRect.top), Offset(centerRect.right, centerRect.top), centerPaint);
    canvas.drawLine(Offset(centerRect.right, centerRect.top), Offset(centerRect.right, centerRect.top + centerLength), centerPaint);
    // Center BL
    canvas.drawLine(Offset(centerRect.left, centerRect.bottom - centerLength), Offset(centerRect.left, centerRect.bottom), centerPaint);
    canvas.drawLine(Offset(centerRect.left, centerRect.bottom), Offset(centerRect.left + centerLength, centerRect.bottom), centerPaint);
    // Center BR
    canvas.drawLine(Offset(centerRect.right - centerLength, centerRect.bottom), Offset(centerRect.right, centerRect.bottom), centerPaint);
    canvas.drawLine(Offset(centerRect.right, centerRect.bottom), Offset(centerRect.right, centerRect.bottom - centerLength), centerPaint);
  }

  @override
  bool shouldRepaint(covariant _ScannerOverlayPainter oldDelegate) => false;
}
