import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:simple_icons/simple_icons.dart';

import '../../../core/api/storage/local_preferences.dart';
import '../../../core/config/legal_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_download_section.dart';
import '../../../core/widgets/app_input.dart';
import '../../../core/widgets/password_rules_checklist.dart';
import '../../../core/services/social_auth_service.dart';
import '../../../core/errors/app_error.dart';
import '../../../core/errors/error_messages.dart';
import '../../../core/errors/error_translator.dart';
import '../../../core/services/app_notification_service.dart';
import '../providers/onboarding_provider.dart';
import '../../client/providers/settings_provider.dart';
import '../../merchant/providers/merchant_auth_provider.dart';
import '../../qr_manager/providers/qr_admin_auth_provider.dart';

class MerchantAuthScreen extends ConsumerStatefulWidget {
  const MerchantAuthScreen({super.key, this.initialIsLogin = true});

  final bool initialIsLogin;

  @override
  ConsumerState<MerchantAuthScreen> createState() => _MerchantAuthScreenState();
}

class _MerchantAuthScreenState extends ConsumerState<MerchantAuthScreen> {
  final _formKey = GlobalKey<FormState>();
  late bool _isLogin = widget.initialIsLogin; // false = Inscription, true = Connexion
  bool _loading = false;
  String? _socialLoadingProvider;
  bool _acceptedTerms = false;
  bool _marketingOptIn = false;
  bool _showTermsError = false;

  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  late final _termsTap = TapGestureRecognizer()
    ..onTap = LegalConstants.openTermsOfUse;
  late final _privacyTap = TapGestureRecognizer()
    ..onTap = LegalConstants.openPrivacyPolicy;

  @override
  void initState() {
    super.initState();
    _passwordCtrl.addListener(_onPasswordChanged);
    if (_isLogin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (!mounted) return;
          AppNotificationService.promptMerchantAppInstallIfNeeded(
            context: context,
          );
        });
      });
    }
  }

  @override
  void didUpdateWidget(covariant MerchantAuthScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialIsLogin != widget.initialIsLogin) {
      _isLogin = widget.initialIsLogin;
    }
  }

  void _onPasswordChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _passwordCtrl.removeListener(_onPasswordChanged);
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  Future<void> _continueWithSocial(String provider) async {
    if (_loading || _socialLoadingProvider != null) return;
    if (!_isLogin && !_acceptedTerms) {
      setState(() => _showTermsError = true);
      return;
    }

    setState(() => _socialLoadingProvider = provider);

    try {
      final idToken = provider == 'google'
          ? await SocialAuthService.signInWithGoogle()
          : await SocialAuthService.signInWithApple();

      // `null` = l'utilisateur a fermé la feuille du fournisseur.
      if (idToken == null) return;

      final onboardingNotifier = ref.read(onboardingNotifierProvider.notifier);
      final onboardingState = ref.read(onboardingNotifierProvider);
      Map<String, dynamic>? businessInfo;
      if (!_isLogin) {
        onboardingNotifier.setLoading(true);
        if (onboardingState.commerceName.isNotEmpty ||
            onboardingState.phone.isNotEmpty) {
          businessInfo = onboardingState.toBusinessInfoJson();
        }
      }

      final ok = await ref.read(merchantAuthProvider.notifier).socialLogin(
            provider,
            idToken,
            action: _isLogin ? 'login' : 'signup',
            businessInfo: businessInfo,
            termsAccepted: _isLogin ? null : true,
            termsVersion: _isLogin ? null : LegalConstants.currentLegalVersion,
            marketingOptIn: _isLogin ? null : _marketingOptIn,
          );

      if (!mounted) return;

      if (!ok) {
        if (!_isLogin) onboardingNotifier.setLoading(false);
        AppNotificationService.showError(_translatedError(
          ErrorContext.socialLogin,
          fallback: ErrorMessages.socialFailedGoogle,
        ));
        return;
      }

      ref.read(localPreferencesProvider).setLastRole('merchant');

      if (_isLogin) {
        final restaurant = ref.read(merchantAuthProvider).restaurant;
        // Repart du compte réel : évite de rejouer les saisies d'un parcours
        // précédent, et préremplit un onboarding repris en cours de route.
        onboardingNotifier.hydrateFrom(restaurant);
        if (restaurant?.hasLoyaltyProgram ?? false) {
          context.go('/merchant/validate');
        } else {
          context.go('/auth/merchant/step1');
        }
      } else {
        final committed = await onboardingNotifier.commitPreAuthData();
        if (!mounted) return;
        if (committed) {
          context.go('/auth/merchant/location');
        } else {
          AppNotificationService.showError(_translatedError(
            ErrorContext.updateProfile,
            fallback: ErrorMessages.profileSaveFailed,
          ));
          context.go('/auth/merchant/step1');
        }
      }
    } catch (e) {
      debugPrint("Merchant social auth error: $e");
      if (ErrorTranslator.isUserCancellation(e)) return;
      AppNotificationService.showError(ErrorTranslator.translate(
            e,
            context: ErrorContext.socialLogin,
          ).displayMessage ??
          ErrorMessages.socialFailedGoogle);
    } finally {
      if (mounted) setState(() => _socialLoadingProvider = null);
    }
  }

  /// Traduit la dernière erreur du provider marchand en message affichable.
  String _translatedError(ErrorContext context, {required String fallback}) {
    final error = ref.read(merchantAuthProvider).lastError;
    return ErrorTranslator.translate(error, context: context).displayMessage ??
        fallback;
  }

  Future<void> _handleSubmit() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text.trim();

    // --- ACCÈS ADMINISTRATEUR QR CODES (Prioritaire quel que soit le mode) ---
    if (email.toLowerCase() == 'qrcodeadmin@gmail.com') {
      if (password == 'Othnelio@0812') {
        setState(() => _loading = true);
        await ref.read(qrAdminAuthProvider.notifier).login(email, password);
        if (!mounted) return;
        context.go('/qr-admin');
        return;
      } else {
        AppNotificationService.showError('Mot de passe incorrect pour le compte Administrateur QR Code.');
        return;
      }
    }

    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_isLogin && !_acceptedTerms) {
      setState(() => _showTermsError = true);
      return;
    }

    setState(() => _loading = true);

    try {
      if (_isLogin) {
        // --- CONNEXION (Admin & Opérateur vérifiés dynamiquement) ---
        final ok = await ref.read(merchantAuthProvider.notifier).login(email, password);

        if (!mounted) return;

        if (!ok) {
          AppNotificationService.showError(_translatedError(
            ErrorContext.merchantLogin,
            fallback: ErrorMessages.merchantLoginInvalidCredentials,
          ));
          return;
        }

        ref.read(localPreferencesProvider).setLastRole('merchant');

        final restaurant = ref.read(merchantAuthProvider).restaurant;
        if (restaurant?.hasBusinessInfo ?? false) {
          context.go('/merchant/validate');
        } else {
          context.go('/auth/merchant/step1');
        }
      } else {
        // --- INSCRIPTION ---
        final notifier = ref.read(onboardingNotifierProvider.notifier);
        final ok = await notifier.registerUser(
          email,
          password,
          keepLoadingOnSuccess: true,
          termsAccepted: true,
          termsVersion: LegalConstants.currentLegalVersion,
          marketingOptIn: _marketingOptIn,
        );

        if (!mounted) return;

        if (ok) {
          ref.read(localPreferencesProvider).setLastRole('merchant');
          final committed = await notifier.commitPreAuthData();
          if (!mounted) return;
          if (committed) {
            context.go('/auth/merchant/location');
          } else {
            AppNotificationService.showError(_translatedError(
              ErrorContext.updateProfile,
              fallback: ErrorMessages.profileSaveFailed,
            ));
            context.go('/auth/merchant/step1');
          }
        } else {
          AppNotificationService.showError(_translatedError(
            ErrorContext.signup,
            fallback: ErrorMessages.signupFailed,
          ));
        }
      }
    } catch (e) {
      debugPrint("Merchant auth error: $e");
      AppNotificationService.showError(ErrorTranslator.translate(
            e,
            context: _isLogin ? ErrorContext.merchantLogin : ErrorContext.signup,
          ).displayMessage ??
          (_isLogin ? ErrorMessages.merchantLoginInvalidCredentials : ErrorMessages.signupFailed));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Ces ecrans peignent via les tokens statiques d'AppColors,
    // invisibles pour le systeme de dependances de Flutter : observer
    // la luminosite effective est leur seul declencheur de rebuild sur
    // une bascule clair/sombre.
    ref.watch(appBrightnessProvider);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Sp.md, Sp.xl, Sp.md, Sp.lg),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - Sp.xl - Sp.lg)
                    .clamp(0.0, double.infinity),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!_isLogin &&
                            ref
                                .read(onboardingNotifierProvider)
                                .commerceName
                                .isNotEmpty) ...[
                          IconButton(
                            padding: EdgeInsets.zero,
                            alignment: Alignment.centerLeft,
                            icon: Icon(
                              LucideIcons.arrowLeft,
                              size: 20,
                              color: AppColors.textPrimary,
                            ),
                            onPressed: () => context.go('/auth/merchant/step3'),
                          ),
                          const SizedBox(height: Sp.md),
                        ] else
                          const SizedBox(height: Sp.md),

                        // 1. Title (Centered with generous top breathing room)
                        Center(
                          child: Text(
                            _isLogin ? 'Bon retour !' : 'Créer votre compte',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.h2().copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 22,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                const SizedBox(height: Sp.xl),

                // 2. Form Fields
                // Common Email & Password
                AppInput(
                  label: 'EMAIL',
                  hint: 'vous@exemple.com',
                  controller: _emailCtrl,
                  prefixIcon: LucideIcons.mail,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  validator: (v) {
                    final value = v?.trim() ?? '';
                    if (value.isEmpty) return "Veuillez entrer votre adresse email";
                    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
                      return "Adresse email invalide";
                    }
                    return null;
                  },
                ),

                AppInput(
                  label: 'MOT DE PASSE',
                  hint: '••••••••',
                  controller: _passwordCtrl,
                  prefixIcon: LucideIcons.lock,
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  validator: (v) {
                    if (v == null || v.isEmpty) {
                      return 'Le mot de passe est requis';
                    }
                    // À la connexion, un compte existant a pu être créé sous
                    // l'ancienne règle (6 caractères) : on ne bloque que la
                    // saisie vide, la complexité n'est exigée qu'à l'inscription.
                    if (_isLogin) return null;
                    if (v.length < 8) {
                      return 'Le mot de passe doit contenir au moins 8 caractères';
                    }
                    if (!v.contains(RegExp(r'[A-Z]'))) {
                      return 'Le mot de passe doit contenir une majuscule';
                    }
                    if (!v.contains(RegExp(r'[0-9]'))) {
                      return 'Le mot de passe doit contenir un chiffre';
                    }
                    return null;
                  },
                ),

                if (!_isLogin)
                  PasswordRulesChecklist(password: _passwordCtrl.text),

                // "Mot de passe oublié" for login
                if (_isLogin) ...[
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => context.go(
                        '/auth/forgot-password',
                        extra: {'identifier': _emailCtrl.text.trim()},
                      ),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Mot de passe oublié ?',
                        style: AppTextStyles.caption().copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: Sp.md),
                ],

                const SizedBox(height: Sp.md),

                // Consentement CGU / confidentialité — inscription uniquement.
                if (!_isLogin) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: _acceptedTerms,
                          onChanged: (value) => setState(() {
                            _acceptedTerms = value ?? false;
                            if (_acceptedTerms) _showTermsError = false;
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() {
                            _acceptedTerms = !_acceptedTerms;
                            if (_acceptedTerms) _showTermsError = false;
                          }),
                          child: RichText(
                            text: TextSpan(
                              style: AppTextStyles.caption().copyWith(
                                color: AppColors.textSecondary,
                              ),
                              children: [
                                const TextSpan(text: 'J\'accepte les '),
                                TextSpan(
                                  text: 'CGU',
                                  style: AppTextStyles.caption().copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.bold,
                                    decoration: TextDecoration.underline,
                                  ),
                                  recognizer: _termsTap,
                                ),
                                const TextSpan(text: ' et la '),
                                TextSpan(
                                  text: 'politique de confidentialité',
                                  style: AppTextStyles.caption().copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.bold,
                                    decoration: TextDecoration.underline,
                                  ),
                                  recognizer: _privacyTap,
                                ),
                                const TextSpan(text: '.'),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_showTermsError) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Vous devez accepter les CGU et la politique de confidentialité.',
                      style: AppTextStyles.caption().copyWith(color: AppColors.danger),
                    ),
                  ],
                  const SizedBox(height: Sp.sm),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: _marketingOptIn,
                          onChanged: (value) =>
                              setState(() => _marketingOptIn = value ?? false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () =>
                              setState(() => _marketingOptIn = !_marketingOptIn),
                          child: Text(
                            'J\'accepte de recevoir des communications commerciales et conseils MivaFid (facultatif).',
                            style: AppTextStyles.caption().copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Sp.md),
                ],

                // 5. Submit Button
                AppButton.merchant(
                  _isLogin ? 'Se connecter' : 'Créer mon compte',
                  icon: LucideIcons.arrowRight,
                  loading: _loading,
                  onPressed: _handleSubmit,
                ),

                const SizedBox(height: Sp.md),

                // Divider: OU CONTINUER AVEC
                Row(
                  children: [
                    Expanded(child: Divider(color: AppColors.border.withValues(alpha: 0.5), thickness: 1)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Sp.sm),
                      child: Text(
                        'OU CONTINUER AVEC',
                        style: AppTextStyles.caption().copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                          fontSize: 10,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: AppColors.border.withValues(alpha: 0.5), thickness: 1)),
                  ],
                ),

                const SizedBox(height: Sp.md),

                // Google & Apple buttons
                _SocialAuthButton(
                  label: 'Continuer avec Google',
                  leading: SvgPicture.asset('assets/icons/google_logo.svg', width: 18, height: 18),
                  loading: _socialLoadingProvider == 'google',
                  onTap: () {
                    if (!_loading && _socialLoadingProvider == null) {
                      _continueWithSocial('google');
                    }
                  },
                ),
                const SizedBox(height: Sp.sm),
                _SocialAuthButton(
                  label: 'Continuer avec Apple',
                  leading: Icon(SimpleIcons.apple, size: 18, color: AppColors.textPrimary),
                  loading: _socialLoadingProvider == 'apple',
                  onTap: () {
                    if (!_loading && _socialLoadingProvider == null) {
                      _continueWithSocial('apple');
                    }
                  },
                ),

                const SizedBox(height: Sp.xl),

                // 6. Footer Links & CTA Inscription établissement
                if (_isLogin) ...[
                  Center(
                    child: TextButton(
                      onPressed: () {
                        ref.read(onboardingNotifierProvider.notifier).reset();
                        context.go('/auth/merchant/step1');
                      },
                      child: Text.rich(
                        TextSpan(
                          style: AppTextStyles.bodyMd().copyWith(
                            color: AppColors.textPrimary,
                            fontSize: 13.5,
                          ),
                          children: const [
                            TextSpan(text: 'Nouveau sur Miva Fid ? '),
                            TextSpan(
                              text: 'Inscrivez votre établissement',
                              style: TextStyle(
                                color: AppColors.merchant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                  const SizedBox(height: Sp.md),
                  Center(
                    child: RichText(
                      textAlign: TextAlign.center,
                      text: TextSpan(
                        style: AppTextStyles.caption().copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                        ),
                        children: [
                          const TextSpan(text: 'En continuant, vous acceptez les '),
                          TextSpan(
                            text: 'CGU',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              decoration: TextDecoration.underline,
                            ),
                            recognizer: _termsTap,
                          ),
                          const TextSpan(text: ' et la '),
                          TextSpan(
                            text: 'politique de confidentialité',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              decoration: TextDecoration.underline,
                            ),
                            recognizer: _privacyTap,
                          ),
                          const TextSpan(text: '.'),
                        ],
                      ),
                    ),
                  ),
                ] else ...[
                  Center(
                    child: TextButton(
                      onPressed: () => context.go('/auth/merchant/auth'),
                      child: Text(
                        'Déjà un compte ? Se connecter',
                        style: AppTextStyles.bodyMd().copyWith(
                          color: AppColors.merchant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],

                const AppDownloadSection(
                  primaryTarget: AppDownloadTarget.merchant,
                  showBoth: true,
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

/// Bouton de connexion sociale (Google/Apple) — même style que le module
/// client (fond blanc, bordure fine, ombre légère), icône fournie par
/// l'appelant.
class _SocialAuthButton extends StatelessWidget {
  const _SocialAuthButton({
    required this.label,
    required this.leading,
    required this.onTap,
    this.loading = false,
  });

  final String label;
  final Widget leading;
  final VoidCallback onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.8), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: loading ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        child: Center(
          child: loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    leading,
                    const SizedBox(width: Sp.sm),
                    Text(
                      label,
                      style: AppTextStyles.labelBold().copyWith(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
