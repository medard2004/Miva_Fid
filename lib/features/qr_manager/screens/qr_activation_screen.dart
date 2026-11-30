import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/qr_link_helper.dart';
import '../../../core/widgets/miva_qr_code.dart';
import '../../merchant/providers/merchant_auth_provider.dart';
import '../models/managed_qr_code.dart';
import '../providers/qr_manager_providers.dart';

/// Écran / modal de configuration d'un QR code physique sur le terrain.
/// STRICTEMENT RÉSERVÉ AUX MEMBRES DE L'ÉQUIPE MIVAFID.
class QrActivationScreen extends ConsumerStatefulWidget {
  final String qrCodeOrId;
  final ManagedQrCode? initialQr;

  const QrActivationScreen({
    super.key,
    required this.qrCodeOrId,
    this.initialQr,
  });

  @override
  ConsumerState<QrActivationScreen> createState() => _QrActivationScreenState();
}

class _QrActivationScreenState extends ConsumerState<QrActivationScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _codeController;
  late TextEditingController _urlController;
  late TextEditingController _merchantNameController;
  late TextEditingController _locationController;
  late TextEditingController _notesController;

  bool _isSaving = false;
  ManagedQrCode? _currentQr;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _currentQr = widget.initialQr;

    final initialCode = _currentQr?.code ?? widget.qrCodeOrId;
    _codeController = TextEditingController(text: initialCode);
    _urlController = TextEditingController(text: _currentQr?.targetUrl ?? '');
    _merchantNameController =
        TextEditingController(text: _currentQr?.merchantName ?? '');
    _locationController =
        TextEditingController(text: _currentQr?.locationLabel ?? '');
    _notesController = TextEditingController(text: _currentQr?.notes ?? '');

    // Si c'est un lien MivaFid, on démarre sur l'onglet 0, sinon onglet 1
    if (_currentQr?.destinationType == QrDestinationType.mivaFidProgram) {
      _tabController.index = 0;
    } else if (_currentQr?.targetUrl != null && _currentQr!.targetUrl!.isNotEmpty) {
      _tabController.index = 1;
    }

    _loadQrIfNeeded();
  }

  Future<void> _loadQrIfNeeded() async {
    if (_currentQr != null) return;
    final repo = ref.read(qrManagerRepositoryProvider);
    final found = await repo.findByCode(widget.qrCodeOrId);
    if (found != null && mounted) {
      setState(() {
        _currentQr = found;
        _codeController.text = found.code;
        _urlController.text = found.targetUrl ?? '';
        _merchantNameController.text = found.merchantName ?? '';
        _locationController.text = found.locationLabel ?? '';
        _notesController.text = found.notes ?? '';
        if (found.destinationType != QrDestinationType.mivaFidProgram &&
            (found.targetUrl?.isNotEmpty ?? false)) {
          _tabController.index = 1;
        }
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _codeController.dispose();
    _urlController.dispose();
    _merchantNameController.dispose();
    _locationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  /// Applique le programme MivaFid du restaurant connecté ou sélectionné.
  void _applyCurrentRestaurantProgram() {
    final currentRestaurant = ref.read(merchantAuthProvider).restaurant;
    if (currentRestaurant == null) return;

    final token = currentRestaurant.qrToken ?? currentRestaurant.shortCode ?? '';
    final url = QrLinkHelper.buildJoinUrl(token);

    setState(() {
      _urlController.text = url;
      _merchantNameController.text = currentRestaurant.name ?? 'Mon Restaurant';
      if (_locationController.text.isEmpty) {
        _locationController.text = 'Comptoir caisse';
      }
    });

    HapticFeedback.selectionClick();
  }

  /// Prérégler une URL type (Avis Google, Insta, etc.)
  void _presetUrl(String prefix, String defaultLabel) {
    setState(() {
      if (_urlController.text.isEmpty || !_urlController.text.startsWith(prefix)) {
        _urlController.text = prefix;
      }
      if (_locationController.text.isEmpty) {
        _locationController.text = defaultLabel;
      }
    });
    HapticFeedback.selectionClick();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final isStaff = ref.read(isStaffMemberProvider);
    if (!isStaff) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Accès refusé : Seul un membre de l\'équipe MivaFid peut configurer ce QR code.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final restaurant = ref.read(merchantAuthProvider).restaurant;
      final staffId = restaurant?.id ?? 'staff_onboarding';
      final staffName = restaurant?.staffName ?? restaurant?.name ?? 'Membre MivaFid';

      final notifier = ref.read(qrCodesProvider.notifier);
      final updated = await notifier.assignTargetUrl(
        codeOrId: _codeController.text.trim(),
        targetUrl: _urlController.text.trim(),
        merchantName: _merchantNameController.text.trim().isNotEmpty
            ? _merchantNameController.text.trim()
            : null,
        locationLabel: _locationController.text.trim().isNotEmpty
            ? _locationController.text.trim()
            : null,
        notes: _notesController.text.trim().isNotEmpty
            ? _notesController.text.trim()
            : null,
        staffId: staffId,
        staffName: staffName,
      );

      HapticFeedback.heavyImpact();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(LucideIcons.checkCircle2, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'QR Code ${updated.code} configuré avec succès ! Prêt à coller sur le comptoir.',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF16A34A),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
        Navigator.of(context).pop(updated);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de l\'enregistrement : $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isStaff = ref.watch(isStaffMemberProvider);
    final currentRestaurant = ref.watch(merchantAuthProvider).restaurant;
    final code = _codeController.text.trim();
    final redirectUrl = ManagedQrCode.redirectUrlForCode(code);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          _currentQr?.isConfigured == true
              ? 'Modifier le QR Code'
              : 'Activer un QR Code physique',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(LucideIcons.x, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: !isStaff
          ? _buildUnauthorizedView()
          : SafeArea(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Sp.md,
                    vertical: Sp.sm,
                  ),
                  children: [
                    // Badge sécurité Membre MivaFid
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7C3AED).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFF7C3AED).withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            LucideIcons.shieldCheck,
                            size: 18,
                            color: Color(0xFF7C3AED),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Espace Réservé Équipe MivaFid — Activation Terrain',
                              style: AppTextStyles.caption().copyWith(
                                color: const Color(0xFF7C3AED),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Sp.md),

                    // Carte d'aperçu du QR Code physique (Exact design MivaQrCode)
                    Center(
                      child: Column(
                        children: [
                          MivaQrCode(
                            data: redirectUrl,
                            size: 150,
                            showLogo: true,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          const SizedBox(height: Sp.xs + 2),
                          Text(
                            code.isNotEmpty ? code : 'MVF-XXXX',
                            style: AppTextStyles.labelBold().copyWith(
                              fontSize: 18,
                              letterSpacing: 2.0,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            redirectUrl,
                            style: AppTextStyles.caption().copyWith(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Sp.lg),

                    // Onglets : Choix du type de destination
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: TabBar(
                        controller: _tabController,
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicator: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        labelColor: Colors.white,
                        unselectedLabelColor: AppColors.textSecondary,
                        labelStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                        tabs: const [
                          Tab(
                            icon: Icon(LucideIcons.badgePercent, size: 16),
                            text: 'Programme MivaFid',
                          ),
                          Tab(
                            icon: Icon(LucideIcons.link, size: 16),
                            text: 'Lien Personnalisé',
                          ),
                        ],
                        onTap: (index) {
                          if (index == 0 && currentRestaurant != null) {
                            _applyCurrentRestaurantProgram();
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: Sp.md),

                    // Contenu selon l'onglet
                    AnimatedBuilder(
                      animation: _tabController,
                      builder: (context, _) {
                        return _tabController.index == 0
                            ? _buildMivaFidProgramSection(currentRestaurant)
                            : _buildCustomUrlSection();
                      },
                    ),

                    const SizedBox(height: Sp.md),

                    // Champs généraux : Nom de l'établissement & Emplacement
                    Text(
                      'Détails de l\'établissement & du support',
                      style: AppTextStyles.labelBold().copyWith(
                        fontSize: 13,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: Sp.xs),

                    // Nom du commerce
                    TextFormField(
                      controller: _merchantNameController,
                      decoration: InputDecoration(
                        labelText: 'Nom du commerce / restaurant',
                        hintText: 'Ex: Grillade Le Festin',
                        prefixIcon: const Icon(LucideIcons.store, size: 18),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: Sp.sm),

                    // Emplacement du support physique
                    TextFormField(
                      controller: _locationController,
                      decoration: InputDecoration(
                        labelText: 'Emplacement du sticker / support',
                        hintText: 'Ex: Comptoir caisse, Table 5, Porte d\'entrée',
                        prefixIcon: const Icon(LucideIcons.mapPin, size: 18),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: Sp.sm),

                    // Notes libres
                    TextFormField(
                      controller: _notesController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Notes internes (optionnel)',
                        hintText: 'Ex: Sticker format rond 65mm collé par Koffi',
                        prefixIcon: const Icon(LucideIcons.fileText, size: 18),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),

                    const SizedBox(height: Sp.xl),

                    // Bouton de validation
                    SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _save,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF7C3AED),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 2,
                        ),
                        child: _isSaving
                            ? const CircularProgressIndicator(color: Colors.white)
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(LucideIcons.check, size: 20),
                                  const SizedBox(width: 8),
                                  Text(
                                    _currentQr?.isConfigured == true
                                        ? 'Mettre à jour la cible'
                                        : 'Activer le QR Code immédiatement',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: Sp.lg),
                  ],
                ),
              ),
            ),
    );
  }

  /// Section 1 : Configuration automatique pour le programme MivaFid
  Widget _buildMivaFidProgramSection(dynamic currentRestaurant) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (currentRestaurant != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(LucideIcons.store, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        currentRestaurant.name ?? 'Mon Commerce Actuel',
                        style: AppTextStyles.labelBold().copyWith(fontSize: 14),
                      ),
                      Text(
                        'Token: ${currentRestaurant.qrToken ?? currentRestaurant.shortCode ?? "Non défini"}',
                        style: AppTextStyles.caption().copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonal(
                  onPressed: _applyCurrentRestaurantProgram,
                  child: const Text('Sélectionner'),
                ),
              ],
            ),
          ),
          const SizedBox(height: Sp.sm),
        ],

        // Champ URL cible généré
        TextFormField(
          controller: _urlController,
          decoration: InputDecoration(
            labelText: 'Lien du programme MivaFid',
            hintText: 'https://mivafid.app/#/client/onboarding/join?code=...',
            prefixIcon: const Icon(LucideIcons.link2, size: 18),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return 'Veuillez saisir ou générer l\'URL du programme.';
            }
            return null;
          },
        ),
      ],
    );
  }

  /// Section 2 : Configuration d'une URL personnalisée libre (Avis Google, Insta, etc.)
  Widget _buildCustomUrlSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Raccourcis rapides pour commerçant :',
          style: AppTextStyles.caption().copyWith(
            fontWeight: FontWeight.bold,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ActionChip(
              avatar: const Icon(LucideIcons.star, size: 14, color: Color(0xFFF59E0B)),
              label: const Text('Avis Google Maps'),
              onPressed: () => _presetUrl('https://g.page/r/', 'Comptoir — Avis Google'),
            ),
            ActionChip(
              avatar: const Icon(LucideIcons.camera, size: 14, color: Color(0xFFE1306C)),
              label: const Text('Instagram'),
              onPressed: () => _presetUrl('https://instagram.com/', 'Présentoir Instagram'),
            ),
            ActionChip(
              avatar: const Icon(LucideIcons.messageCircle, size: 14, color: Color(0xFF25D366)),
              label: const Text('WhatsApp'),
              onPressed: () => _presetUrl('https://wa.me/228', 'Contact WhatsApp'),
            ),
            ActionChip(
              avatar: const Icon(LucideIcons.utensils, size: 14, color: Color(0xFF2563EB)),
              label: const Text('Menu Digital'),
              onPressed: () => _presetUrl('https://', 'Menu de table'),
            ),
          ],
        ),
        const SizedBox(height: Sp.sm),

        // Champ URL cible libre
        TextFormField(
          controller: _urlController,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            labelText: 'URL de destination (N\'importe quel lien web)',
            hintText: 'https://...',
            prefixIcon: const Icon(LucideIcons.externalLink, size: 18),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return 'Veuillez saisir l\'URL de destination.';
            }
            if (!v.contains('.')) {
              return 'Veuillez saisir une URL valide (ex: https://monsite.com).';
            }
            return null;
          },
        ),
      ],
    );
  }

  /// Écran affiché si un utilisateur non membre essaie d'ouvrir cette interface
  Widget _buildUnauthorizedView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Sp.lg),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(LucideIcons.shieldAlert, size: 64, color: AppColors.danger),
            const SizedBox(height: Sp.md),
            Text(
              'Accès Réservé à l\'Équipe MivaFid',
              textAlign: TextAlign.center,
              style: AppTextStyles.h2().copyWith(color: AppColors.textPrimary),
            ),
            const SizedBox(height: Sp.sm),
            Text(
              'Seuls les membres officiels de l\'équipe MivaFid peuvent associer ou modifier les QR codes physiques d\'établissement.',
              textAlign: TextAlign.center,
              style: AppTextStyles.body().copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: Sp.lg),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Retour'),
            ),
          ],
        ),
      ),
    );
  }
}
