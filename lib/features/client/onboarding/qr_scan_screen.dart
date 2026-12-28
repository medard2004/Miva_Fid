import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:miva_fid/features/client/core/theme/app_colors.dart';
import 'package:miva_fid/features/client/providers/settings_provider.dart';
import 'package:miva_fid/l10n/gen/app_localizations.dart';
import '../../../core/utils/qr_link_helper.dart';
import '../../../core/widgets/offline_action_guard.dart';

/// Fond du chrome caméra — volontairement fixe et neutre, comme n'importe
/// quel viseur d'appareil photo professionnel.
const _kScanChrome = Color(0xFF0E0F12);

/// Écran de scan QR — flux caméra réel (mobile_scanner) avec cadre net
/// et repli ergonomique de saisie manuelle si la caméra est indisponible.
class QrScanScreen extends ConsumerStatefulWidget {
  const QrScanScreen({super.key});

  @override
  ConsumerState<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends ConsumerState<QrScanScreen>
    with TickerProviderStateMixin {
  late final AnimationController _scanController;
  late final Animation<double> _scanAnim;

  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnim;

  late final MobileScannerController _cameraController;

  bool _handled = false;
  bool _hasCameraError = false;

  @override
  void initState() {
    super.initState();

    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    _scanAnim = CurvedAnimation(
      parent: _scanController,
      curve: Curves.easeInOut,
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _pulseAnim = Tween<double>(begin: 1.0, end: 1.025).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _cameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
      torchEnabled: false,
    );
  }

  @override
  void dispose() {
    _scanController.dispose();
    _pulseController.dispose();
    _cameraController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled || capture.barcodes.isEmpty) return;
    final value = capture.barcodes.first.rawValue;
    if (value == null || value.trim().isEmpty) return;
    if (!OfflineActionGuard.checkCanPerform(
      context,
      ref,
      message: 'Connexion requise pour rejoindre un programme de fidélité.',
    )) {
      return;
    }
    _handled = true;
    HapticFeedback.mediumImpact();
    _cameraController.stop();
    _navigateWithScannedValue(value);
  }

  void _navigateWithScannedValue(String rawValue) {
    final trimmed = rawValue.trim();
    final upper = trimmed.toUpperCase();
    if (upper.contains('/Q/') || upper.startsWith('MVF-')) {
      var shortCode = upper;
      if (shortCode.contains('/Q/')) {
        shortCode = shortCode
            .split('/Q/')
            .last
            .split('?')
            .first
            .split('#')
            .first
            .replaceAll('/', '')
            .trim();
      }
      if (shortCode.isNotEmpty) {
        context.pushReplacement('/q/${Uri.encodeComponent(shortCode)}');
        return;
      }
    }

    final token = QrLinkHelper.extractQrToken(trimmed);
    context.pushReplacement(
      '/client/onboarding/join?code=${Uri.encodeComponent(token)}',
      extra: {'code': token},
    );
  }

  Future<void> _openManualEntry() async {
    final t = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 16,
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 24,
        ),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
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
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(LucideIcons.keyboard, color: AppColors.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.qrManualEntryLabel,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t.qrManualEntryHint,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.inkMuted(opacity: 0.7),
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
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border, width: 1.2),
              ),
              child: TextField(
                controller: controller,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                maxLength: 12,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                  color: AppColors.ink,
                ),
                decoration: InputDecoration(
                  hintText: t.qrManualEntryPlaceholder,
                  hintStyle: TextStyle(
                    color: AppColors.inkMuted(opacity: 0.5),
                    fontSize: 14,
                    letterSpacing: 0.5,
                    fontWeight: FontWeight.w500,
                  ),
                  counterText: '',
                  prefixIcon: const Icon(LucideIcons.hash, color: AppColors.primary, size: 20),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
                onSubmitted: (v) => Navigator.pop(sheetContext, v.trim()),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.pop(sheetContext, controller.text.trim()),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(LucideIcons.check, size: 18, color: Colors.white),
                label: Text(
                  t.commonValidate,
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
      ),
    );

    if (code != null && code.trim().isNotEmpty && mounted) {
      if (!OfflineActionGuard.checkCanPerform(
        context,
        ref,
        message: 'Connexion requise pour rejoindre un programme de fidélité.',
      )) {
        return;
      }
      _handled = true;
      _navigateWithScannedValue(code);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appBrightnessProvider);
    final t = AppLocalizations.of(context)!;
    final size = MediaQuery.of(context).size;
    final frameW = size.width * 0.76;
    final frameH = frameW;

    return Scaffold(
      backgroundColor: _kScanChrome,
      body: Stack(
        children: [
          // ── Flux caméra réel (uniquement si pas d'erreur matérielle) ─────
          if (!_hasCameraError) ...[
            Positioned.fill(
              child: MobileScanner(
                controller: _cameraController,
                onDetect: _onDetect,
                errorBuilder: (context, error) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && !_hasCameraError) {
                      setState(() => _hasCameraError = true);
                    }
                  });
                  return const SizedBox.shrink();
                },
              ),
            ),
            // Voile sombre pour garder l'overlay lisible sur l'image caméra.
            Positioned.fill(
              child: IgnorePointer(
                child: Container(color: Colors.black.withValues(alpha: 0.32)),
              ),
            ),
          ],

          SafeArea(
            child: Column(
              children: [
                _buildAppBar(context, t),

                if (_hasCameraError)
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: _buildCameraErrorCard(t),
                      ),
                    ),
                  )
                else ...[
                  const Spacer(flex: 2),

                  // ── Cadre QR animé ────────────────────────────────────────
                  _buildScanFrame(frameW, frameH),

                  const SizedBox(height: 36),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      t.qrPlaceInFrame,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Bouton de saisie manuelle stylisé
                  _buildBottomManualEntryButton(t),

                  const Spacer(flex: 3),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar(BuildContext context, AppLocalizations t) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: t.commonBack,
            child: GestureDetector(
              onTap: () => context.go('/client/wallet'),
              behavior: HitTestBehavior.opaque,
              child: const SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: Text(
                t.qrScanTitle.toUpperCase(),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
            ),
          ),
          if (!_hasCameraError)
            Semantics(
              button: true,
              label: t.qrToggleFlash,
              child: GestureDetector(
                onTap: () => _cameraController.toggleTorch(),
                behavior: HitTestBehavior.opaque,
                child: const SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(LucideIcons.zap, color: Colors.white, size: 20),
                ),
              ),
            )
          else
            const SizedBox(width: 44),
        ],
      ),
    );
  }

  /// Carte épurée et moderne quand la caméra est indisponible (émulateur, permission, etc.)
  Widget _buildCameraErrorCard(AppLocalizations t) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 380),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: const Color(0xFF14161E),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.1),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Badge icône
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: const Color(0xFF241C24),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFF87171).withValues(alpha: 0.3),
                width: 1.2,
              ),
            ),
            child: const Center(
              child: Icon(
                LucideIcons.cameraOff,
                size: 28,
                color: Color(0xFFF87171),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Titre sans-serif moderne (remplace l'ancien serif Cormorant)
          Text(
            t.qrCameraUnavailableTitle,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: Colors.white,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),

          // Message explicatif
          Text(
            t.qrCameraUnavailableMessage,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              height: 1.5,
              color: Colors.white.withValues(alpha: 0.65),
            ),
          ),
          const SizedBox(height: 26),

          // Bouton principal de saisie manuelle
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _openManualEntry,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(LucideIcons.keyboard, size: 18, color: Colors.white),
              label: Text(
                t.qrManualEntryLabel,
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Bouton discret pour réessayer la caméra
          TextButton.icon(
            onPressed: () {
              setState(() => _hasCameraError = false);
              _cameraController.start();
            },
            icon: const Icon(LucideIcons.refreshCw, size: 14, color: Colors.white54),
            label: Text(
              'Réessayer la caméra',
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white60,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScanFrame(double frameW, double frameH) {
    return AnimatedBuilder(
      animation: _pulseAnim,
      builder: (context, child) {
        return Transform.scale(
          scale: _pulseAnim.value,
          child: child,
        );
      },
      child: SizedBox(
        width: frameW,
        height: frameH,
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.5),
                  width: 1.2,
                ),
              ),
            ),
            ..._buildCorners(frameW, frameH),
            AnimatedBuilder(
              animation: _scanAnim,
              builder: (context, _) {
                final top = 16.0 + (frameH - 32) * _scanAnim.value;
                return Positioned(
                  left: 20,
                  right: 20,
                  top: top,
                  child: Container(
                    height: 2,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          AppColors.primary.withValues(alpha: 0.9),
                          AppColors.primary,
                          AppColors.primary.withValues(alpha: 0.9),
                          Colors.transparent,
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.5),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomManualEntryButton(AppLocalizations t) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _openManualEntry,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.25),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  LucideIcons.keyboard,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Text(
                  t.qrManualEntryLabel,
                  style: GoogleFonts.plusJakartaSans(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Génère 4 coins d'angle positionnés aux coins du cadre.
  List<Widget> _buildCorners(double w, double h) {
    const len = 22.0;
    const thick = 2.5;
    const r = 24.0;
    const color = Colors.white;

    return [
      const Positioned(
        left: 0,
        top: 0,
        child: _Corner(
          len: len,
          thick: thick,
          r: r,
          color: color,
          flipX: false,
          flipY: false,
        ),
      ),
      const Positioned(
        right: 0,
        top: 0,
        child: _Corner(
          len: len,
          thick: thick,
          r: r,
          color: color,
          flipX: true,
          flipY: false,
        ),
      ),
      const Positioned(
        left: 0,
        bottom: 0,
        child: _Corner(
          len: len,
          thick: thick,
          r: r,
          color: color,
          flipX: false,
          flipY: true,
        ),
      ),
      const Positioned(
        right: 0,
        bottom: 0,
        child: _Corner(
          len: len,
          thick: thick,
          r: r,
          color: color,
          flipX: true,
          flipY: true,
        ),
      ),
    ];
  }
}

/// Coin d'angle tracé via CustomPaint.
class _Corner extends StatelessWidget {
  final double len;
  final double thick;
  final double r;
  final Color color;
  final bool flipX;
  final bool flipY;

  const _Corner({
    required this.len,
    required this.thick,
    required this.r,
    required this.color,
    required this.flipX,
    required this.flipY,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.scale(
      scaleX: flipX ? -1 : 1,
      scaleY: flipY ? -1 : 1,
      child: SizedBox(
        width: len + r,
        height: len + r,
        child: CustomPaint(
          painter: _CornerPainter(len: len, thick: thick, r: r, color: color),
        ),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  final double len, thick, r;
  final Color color;

  const _CornerPainter({
    required this.len,
    required this.thick,
    required this.r,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = thick
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(0, len)
      ..lineTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r), clockwise: true)
      ..lineTo(len + r, 0);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_CornerPainter old) => false;
}
