import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/qr_link_helper.dart';
import '../models/managed_qr_code.dart';
import '../providers/qr_manager_providers.dart';
import 'qr_activation_screen.dart';

/// Écran de gestion et de redirection de la route `/q/:code`.
/// Détecte l'URL de destination, incrémente les statistiques de scan,
/// et gère le cas d'un QR code vierge selon que le visiteur est membre de l'équipe ou public.
class QrRedirectScreen extends ConsumerStatefulWidget {
  final String code;

  const QrRedirectScreen({super.key, required this.code});

  @override
  ConsumerState<QrRedirectScreen> createState() => _QrRedirectScreenState();
}

class _QrRedirectScreenState extends ConsumerState<QrRedirectScreen> {
  bool _isLoading = true;
  ManagedQrCode? _qrCode;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _resolveQrCode();
  }

  Future<void> _resolveQrCode() async {
    setState(() => _isLoading = true);

    try {
      final repo = ref.read(qrManagerRepositoryProvider);
      final qr = await repo.findByCode(widget.code, trackScan: true);

      if (!mounted) return;

      if (qr != null) {
        setState(() {
          _qrCode = qr;
          _isLoading = false;
        });

        // Si le QR code est assigné et a une cible valide -> Redirection immédiate
        if (qr.isConfigured) {
          // Incrémente le compteur en tâche de fond
          repo.recordScan(qr.code);
          _performRedirect(qr.targetUrl!);
        }
      } else {
        // Le code n'existe pas dans la base
        setState(() {
          _isLoading = false;
          _qrCode = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  Future<void> _performRedirect(String url) async {
    // Si la cible est un lien d'adhésion MivaFid (?code=...), on redirige directement dans l'app
    final extractedToken = QrLinkHelper.extractQrToken(url);
    if (extractedToken.isNotEmpty &&
        extractedToken != url.trim() &&
        (url.contains('/join') || url.contains('/client/onboarding/join'))) {
      if (mounted) {
        context.pushReplacement(
          '/client/onboarding/join?code=${Uri.encodeComponent(extractedToken)}',
          extra: {'code': extractedToken},
        );
      }
      return;
    }

    final uri = Uri.tryParse(url);
    if (uri != null) {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    }
  }

  void _openActivation() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.92,
        child: QrActivationScreen(
          qrCodeOrId: widget.code,
          initialQr: _qrCode,
        ),
      ),
    ).then((_) {
      // Recharger après configuration
      _resolveQrCode();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isStaff = ref.watch(isStaffMemberProvider);

    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: CircularProgressIndicator(
                    color: Color(0xFF7C3AED),
                    strokeWidth: 3,
                  ),
                ),
              ),
              const SizedBox(height: Sp.md),
              Text(
                'Connexion en cours...',
                style: AppTextStyles.labelBold().copyWith(fontSize: 16),
              ),
              const SizedBox(height: 4),
              Text(
                'Redirection vers le programme de l\'établissement',
                style: AppTextStyles.caption().copyWith(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(Sp.lg),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(LucideIcons.circleAlert, size: 48, color: AppColors.danger),
                const SizedBox(height: Sp.md),
                Text('Erreur de chargement', style: AppTextStyles.h2()),
                const SizedBox(height: Sp.xs),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body().copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: Sp.lg),
                ElevatedButton(
                  onPressed: _resolveQrCode,
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Cas 1 : QR Code Actif configuré (avec bouton de secours si la popup browser est bloquée)
    if (_qrCode != null && _qrCode!.isConfigured) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(Sp.lg),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(LucideIcons.checkCircle2, size: 56, color: Color(0xFF16A34A)),
                const SizedBox(height: Sp.md),
                Text(
                  _qrCode!.merchantName ?? 'Bienvenue !',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.h2(),
                ),
                const SizedBox(height: Sp.xs),
                Text(
                  'Vous êtes redirigé vers l\'établissement...',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body().copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: Sp.lg),
                ElevatedButton.icon(
                  onPressed: () => _performRedirect(_qrCode!.targetUrl!),
                  icon: const Icon(LucideIcons.externalLink, size: 18),
                  label: const Text('Accéder directement au lien'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7C3AED),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                if (isStaff) ...[
                  const SizedBox(height: Sp.md),
                  TextButton.icon(
                    onPressed: _openActivation,
                    icon: const Icon(LucideIcons.settings, size: 16),
                    label: const Text('Modifier ce QR Code (Staff)'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    // Cas 2 : QR Code Révoqué
    if (_qrCode != null && _qrCode!.status == QrCodeStatus.revoked) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(Sp.lg),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(LucideIcons.ban, size: 56, color: Color(0xFFDC2626)),
                const SizedBox(height: Sp.md),
                Text('Support QR Inactif', style: AppTextStyles.h2()),
                const SizedBox(height: Sp.xs),
                Text(
                  'Ce sticker ou chevalet a été désactivé par l\'équipe MivaFid.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body().copyWith(color: AppColors.textSecondary),
                ),
                if (isStaff) ...[
                  const SizedBox(height: Sp.lg),
                  ElevatedButton(
                    onPressed: _openActivation,
                    child: const Text('Réactiver / Reconfigurer ce code'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    // Cas 3 : QR Code Vierge ou Non Existant
    // Si l'utilisateur est membre du staff -> Propose directement l'activation terrain
    if (isStaff) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('QR Code Détecté'),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(Sp.lg),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: const Color(0xFF7C3AED).withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(LucideIcons.qrCode, color: Color(0xFF7C3AED), size: 32),
                ),
                const SizedBox(height: Sp.md),
                Text(
                  'Code physique : ${widget.code.toUpperCase()}',
                  style: AppTextStyles.h2(),
                ),
                const SizedBox(height: Sp.xs),
                Text(
                  'Ce QR code pré-imprimé est vierge et prêt à être associé au commerce de votre choix.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body().copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: Sp.lg),
                ElevatedButton.icon(
                  onPressed: _openActivation,
                  icon: const Icon(LucideIcons.sparkles, size: 18),
                  label: const Text('Associer à un commerce maintenant'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7C3AED),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Cas 4 : Visiteur Public sur un QR Code non configuré
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(Sp.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(LucideIcons.store, color: AppColors.primary, size: 36),
              ),
              const SizedBox(height: Sp.md),
              Text(
                'Bientôt Disponible',
                style: AppTextStyles.h2(),
              ),
              const SizedBox(height: Sp.xs),
              Text(
                'Ce QR Code MivaFid n\'a pas encore été configuré par son établissement. Revenez très bientôt !',
                textAlign: TextAlign.center,
                style: AppTextStyles.body().copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: Sp.xl),
              OutlinedButton(
                onPressed: () => context.go('/client/onboarding'),
                child: const Text('Découvrir MivaFid'),
              ),
              const SizedBox(height: Sp.lg),
              TextButton(
                onPressed: () => context.push('/auth/merchant/auth'),
                child: Text(
                  'Membre de l\'équipe ? Se connecter',
                  style: AppTextStyles.caption().copyWith(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
