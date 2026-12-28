import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_input.dart';
import '../../../core/api/core/api_exceptions.dart';
import '../../../core/errors/app_error.dart';
import '../../../core/errors/error_messages.dart';
import '../../../core/errors/error_translator.dart';
import '../../../core/services/app_notification_service.dart';
import '../../client/providers/settings_provider.dart';
import '../../merchant/providers/merchant_auth_provider.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  final String? initialIdentifier;

  const ForgotPasswordScreen({super.key, this.initialIdentifier});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialIdentifier?.trim();
    if (initial != null && initial.isNotEmpty && initial.contains('@')) {
      _emailCtrl.text = initial;
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  String get _identifier => _emailCtrl.text.trim().toLowerCase();

  Future<void> _sendResetLink() async {
    if (_loading) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    try {
      final ok = await ref
          .read(merchantAuthProvider.notifier)
          .forgotPassword(_identifier);

      if (!mounted) return;

      final error = ok ? null : ref.read(merchantAuthProvider).lastError;
      if (ok || (error is ValidationException && error.statusCode != 429)) {
        AppNotificationService.showSuccess('Code OTP envoyé par e-mail !');
        context.pushReplacement(
          '/auth/merchant/verify-otp',
          extra: {'identifier': _identifier},
        );
        return;
      }

      AppNotificationService.showError(ErrorTranslator.translate(
            error,
            context: ErrorContext.merchantForgotPassword,
          ).displayMessage ??
          ErrorMessages.forgotSendFailed);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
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
        child: Column(
          children: [
            // ── App Bar row ──
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Sp.sm,
                vertical: Sp.xs,
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 20,
                      color: AppColors.textPrimary,
                    ),
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/auth/merchant/auth');
                      }
                    },
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: Sp.md,
                  vertical: Sp.sm,
                ),
                child: _buildForm(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Form View ──────────────────────────────────────────────────────────────
  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: Sp.md),

          // Icon
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.merchantTint,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              LucideIcons.keyRound,
              color: AppColors.merchant,
              size: 24,
            ),
          ).animate().fadeIn(duration: 300.ms).scale(begin: const Offset(0.8, 0.8)),

          const SizedBox(height: Sp.md),

          // Title
          Text(
            'Mot de passe oublié ?',
            style: AppTextStyles.h2().copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 20,
              color: AppColors.textPrimary,
            ),
          ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.12, end: 0),

          const SizedBox(height: Sp.md),

          AppInput(
            label: 'ADRESSE EMAIL',
            hint: 'vous@exemple.com',
            controller: _emailCtrl,
            prefixIcon: LucideIcons.mail,
            accentColor: AppColors.merchant,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            validator: (v) {
              final value = v?.trim() ?? '';
              if (value.isEmpty) {
                return 'Veuillez entrer votre adresse email';
              }
              if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) {
                return 'Adresse email invalide';
              }
              return null;
            },
          ).animate(delay: 100.ms).fadeIn(duration: 350.ms),

          const SizedBox(height: Sp.md),

          // Send button
          AppButton.merchant(
            'Envoyer le code',
            icon: LucideIcons.send,
            loading: _loading,
            onPressed: _sendResetLink,
          ).animate(delay: 150.ms).fadeIn(duration: 350.ms),

          const SizedBox(height: Sp.xl),

          // Info note
          Container(
            padding: const EdgeInsets.all(Sp.md),
            decoration: BoxDecoration(
              color: AppColors.merchantTint.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.merchant.withValues(alpha: 0.15),
                width: 1.5,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  LucideIcons.info,
                  color: AppColors.merchant,
                  size: 18,
                ),
                const SizedBox(width: Sp.sm),
                Expanded(
                  child: Text(
                    'Vérifiez votre dossier spam si vous ne recevez pas l\'email dans les prochaines minutes.',
                    style: AppTextStyles.caption().copyWith(
                      color: AppColors.merchant,
                      height: 1.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ).animate(delay: 200.ms).fadeIn(duration: 350.ms),
        ],
      ),
    );
  }
}
