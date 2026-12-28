import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../core/services/app_notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/miva_qr_code.dart';
import '../models/managed_qr_code.dart';
import '../providers/qr_manager_providers.dart';

/// Page 1 : Scanner un QR code vide et y associer directement un lien.
class QrScanAndAssignScreen extends ConsumerStatefulWidget {
  const QrScanAndAssignScreen({
    super.key,
    this.isActive = true,
  });

  final bool isActive;

  @override
  ConsumerState<QrScanAndAssignScreen> createState() =>
      _QrScanAndAssignScreenState();
}

class _QrScanAndAssignScreenState extends ConsumerState<QrScanAndAssignScreen>
    with WidgetsBindingObserver {
  MobileScannerController? _scannerController;
  final TextEditingController _manualCodeController = TextEditingController();

  bool _isCameraActive = false;
  bool _isProcessing = false;
  String? _scannedCode;
  ManagedQrCode? _detectedQr;

  // Formulaire d'assignation
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _merchantNameController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant QrScanAndAssignScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive && !widget.isActive) {
      _stopCamera();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _stopCamera();
    }
  }

  void _startCamera() {
    if (_isCameraActive) return;
    _scannerController?.dispose();
    _scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
      torchEnabled: false,
      autoStart: true,
    );
    setState(() => _isCameraActive = true);
  }

  void _stopCamera() {
    final ctrl = _scannerController;
    _scannerController = null;
    if (ctrl != null) {
      ctrl.stop();
      ctrl.dispose();
    }
    if (mounted && _isCameraActive) {
      setState(() => _isCameraActive = false);
    } else {
      _isCameraActive = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scannerController?.dispose();
    _scannerController = null;
    _manualCodeController.dispose();
    _urlController.dispose();
    _merchantNameController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  void _onBarcodeDetected(BarcodeCapture capture) {
    if (_isProcessing || capture.barcodes.isEmpty) return;
    final raw = capture.barcodes.first.rawValue;
    if (raw == null || raw.trim().isEmpty) return;

    _stopCamera();
    _handleCode(raw);
  }

  Future<void> _handleCode(String raw) async {
    setState(() => _isProcessing = true);
    HapticFeedback.mediumImpact();

    // Normalisation du code (ex: https://.../q/MVF-8K9P -> MVF-8K9P)
    var code = raw.trim().toUpperCase();
    if (code.contains('/Q/')) {
      code = code.split('/Q/').last.split('?').first.split('#').first.replaceAll('/', '').trim();
    }

    final repo = ref.read(qrManagerRepositoryProvider);
    final found = await repo.findByCode(code);

    setState(() {
      _scannedCode = code;
      _detectedQr = found;
      _isProcessing = false;
      if (found != null) {
        _urlController.text = found.targetUrl ?? '';
        _merchantNameController.text = found.merchantName ?? '';
        _locationController.text = found.locationLabel ?? '';
      } else {
        _urlController.clear();
        _merchantNameController.clear();
        _locationController.clear();
      }
    });

    if (mounted) {
      _showAssignmentModal();
    }
  }

  void _showAssignmentModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalContext, setModalState) {
          final code = _scannedCode ?? 'MVF-XXXX';
          final redirectUrl = ManagedQrCode.redirectUrlForCode(code);
          final isAlreadyConfigured = _detectedQr?.isConfigured ?? false;

          return Container(
            height: MediaQuery.of(context).size.height * 0.88,
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(modalContext).viewInsets.bottom + Sp.md,
              top: Sp.md,
              left: Sp.md,
              right: Sp.md,
            ),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Form(
              key: _formKey,
              child: ListView(
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: Sp.sm),

                  // En-tête : Titre & Statut
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF7C3AED).withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(LucideIcons.qrCode,
                            color: Color(0xFF7C3AED), size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAlreadyConfigured
                                  ? 'Modifier le QR Code'
                                  : 'Associer ce QR Code',
                              style: AppTextStyles.labelBold().copyWith(fontSize: 17),
                            ),
                            Text(
                              code,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: isAlreadyConfigured
                                    ? const Color(0xFF16A34A)
                                    : const Color(0xFFF59E0B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(LucideIcons.x),
                        onPressed: () => Navigator.of(modalContext).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: Sp.md),

                  // Aperçu fidèle au design MivaQrCode officiel
                  Center(
                    child: Column(
                      children: [
                        MivaQrCode(
                          data: redirectUrl,
                          size: 130,
                          showLogo: true,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          redirectUrl,
                          style: AppTextStyles.caption().copyWith(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Sp.md),

                  // Raccourcis rapides
                  Text(
                    'Raccourcis types :',
                    style: AppTextStyles.caption().copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ActionChip(
                        avatar: const Icon(LucideIcons.badgePercent,
                            size: 14, color: Color(0xFF7C3AED)),
                        label: const Text('Programme MivaFid'),
                        onPressed: () {
                          setModalState(() {
                            _urlController.text =
                                'https://mivafid.app/#/client/onboarding/join?code=';
                            if (_locationController.text.isEmpty) {
                              _locationController.text = 'Comptoir caisse';
                            }
                          });
                        },
                      ),
                      ActionChip(
                        avatar: const Icon(LucideIcons.star,
                            size: 14, color: Color(0xFFF59E0B)),
                        label: const Text('Avis Google'),
                        onPressed: () {
                          setModalState(() {
                            _urlController.text = 'https://g.page/r/';
                            if (_locationController.text.isEmpty) {
                              _locationController.text = 'Comptoir Avis Google';
                            }
                          });
                        },
                      ),
                      ActionChip(
                        avatar: const Icon(LucideIcons.camera,
                            size: 14, color: Color(0xFFE1306C)),
                        label: const Text('Instagram'),
                        onPressed: () {
                          setModalState(() {
                            _urlController.text = 'https://instagram.com/';
                          });
                        },
                      ),
                      ActionChip(
                        avatar: const Icon(LucideIcons.messageCircle,
                            size: 14, color: Color(0xFF25D366)),
                        label: const Text('WhatsApp'),
                        onPressed: () {
                          setModalState(() {
                            _urlController.text = 'https://wa.me/228';
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: Sp.md),

                  // Champ : URL cible (n'importe quelle URL)
                  TextFormField(
                    controller: _urlController,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: 'Lien derrière le QR code *',
                      hintText: 'https://...',
                      prefixIcon: const Icon(LucideIcons.link, size: 18),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Veuillez saisir un lien pour ce QR code.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: Sp.sm),

                  // Champ : Nom du commerce
                  TextFormField(
                    controller: _merchantNameController,
                    decoration: InputDecoration(
                      labelText: 'Nom du commerce / restaurant',
                      hintText: 'Ex: Le Bon Goût',
                      prefixIcon: const Icon(LucideIcons.store, size: 18),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: Sp.sm),

                  // Champ : Emplacement
                  TextFormField(
                    controller: _locationController,
                    decoration: InputDecoration(
                      labelText: 'Emplacement du support',
                      hintText: 'Ex: Comptoir caisse, Table 4',
                      prefixIcon: const Icon(LucideIcons.mapPin, size: 18),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: Sp.lg),

                  // Bouton d'enregistrement
                  SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        if (!_formKey.currentState!.validate()) return;
                        final notifier = ref.read(qrCodesProvider.notifier);
                        await notifier.assignTargetUrl(
                          codeOrId: code,
                          targetUrl: _urlController.text.trim(),
                          merchantName: _merchantNameController.text.trim().isNotEmpty
                              ? _merchantNameController.text.trim()
                              : null,
                          locationLabel: _locationController.text.trim().isNotEmpty
                              ? _locationController.text.trim()
                              : null,
                          staffId: 'qrcodeadmin@gmail.com',
                          staffName: 'Admin QR',
                        );

                        HapticFeedback.heavyImpact();

                        if (modalContext.mounted) {
                          Navigator.of(modalContext).pop();
                        }
                        if (mounted) {
                          AppNotificationService.showSuccess(
                            'QR Code $code activé avec succès !',
                            context: context,
                          );
                        }
                      },
                      icon: const Icon(LucideIcons.check, size: 18),
                      label: Text(
                        isAlreadyConfigured
                            ? 'Mettre à jour le lien'
                            : 'Valider et activer le QR Code',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                children: [
                  // Zone Scanner Caméra (activation manuelle, fermeture auto)
                  Expanded(
                    child: _isCameraActive && _scannerController != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                MobileScanner(
                                  controller: _scannerController!,
                                  onDetect: _onBarcodeDetected,
                                ),
                                Container(
                                  width: 210,
                                  height: 210,
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: const Color(0xFF7C3AED),
                                      width: 3,
                                    ),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                ),
                                Positioned(
                                  top: 12,
                                  right: 12,
                                  child: Row(
                                    children: [
                                      IconButton.filled(
                                        tooltip: 'Flash',
                                        icon: const Icon(LucideIcons.zap, size: 18),
                                        style: IconButton.styleFrom(
                                          backgroundColor:
                                              Colors.black.withValues(alpha: 0.55),
                                        ),
                                        onPressed: () =>
                                            _scannerController?.toggleTorch(),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton.filled(
                                        tooltip: 'Fermer la caméra',
                                        icon: const Icon(LucideIcons.x, size: 18),
                                        style: IconButton.styleFrom(
                                          backgroundColor:
                                              Colors.black.withValues(alpha: 0.55),
                                        ),
                                        onPressed: _stopCamera,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: AppColors.border.withValues(alpha: 0.65),
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 68,
                                  height: 68,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF7C3AED)
                                        .withValues(alpha: 0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    LucideIcons.camera,
                                    color: Color(0xFF7C3AED),
                                    size: 30,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Scanner un QR code',
                                  style: AppTextStyles.labelBold()
                                      .copyWith(fontSize: 16),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Activez la caméra pour lire un QR code et y associer un lien.',
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.caption().copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                FilledButton.icon(
                                  onPressed: _startCamera,
                                  icon: const Icon(LucideIcons.camera, size: 18),
                                  label: const Text('Activer la caméra'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF7C3AED),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 22,
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    textStyle: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),

                  const SizedBox(height: 12),

                  // Saisie Manuelle en bas (compacte)
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _manualCodeController,
                          textCapitalization: TextCapitalization.characters,
                          decoration: InputDecoration(
                            hintText: 'Code manuel (ex: MVF-8K9P)',
                            prefixIcon: const Icon(LucideIcons.hash, size: 18),
                            filled: true,
                            fillColor: AppColors.surface,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: AppColors.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: AppColors.border.withValues(alpha: 0.7),
                              ),
                            ),
                          ),
                          onSubmitted: (val) {
                            if (val.trim().isNotEmpty) {
                              _handleCode(val);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () {
                          final val = _manualCodeController.text.trim();
                          if (val.isNotEmpty) {
                            _handleCode(val);
                          }
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF7C3AED),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                        ),
                        child: const Text('OK'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
