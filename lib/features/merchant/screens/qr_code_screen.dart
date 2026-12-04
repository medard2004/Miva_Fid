import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../core/widgets/miva_qr_code.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/qr_link_helper.dart';
import '../../../l10n/gen/app_localizations.dart';

import '../providers/merchant_provider.dart';
import '../providers/merchant_auth_provider.dart';
import '../providers/dashboard_stats_provider.dart';
import '../../client/providers/settings_provider.dart';

class QrCodeScreen extends ConsumerStatefulWidget {
  const QrCodeScreen({super.key});

  @override
  ConsumerState<QrCodeScreen> createState() => _QrCodeScreenState();
}

class _QrCodeScreenState extends ConsumerState<QrCodeScreen> {
  final GlobalKey _qrBoundaryKey = GlobalKey();
  bool _isProcessing = false;

  @override
  Widget build(BuildContext context) {
    // Ces ecrans peignent via les tokens statiques d'AppColors,
    // invisibles pour le systeme de dependances de Flutter : observer
    // la luminosite effective est leur seul declencheur de rebuild sur
    // une bascule clair/sombre.
    ref.watch(appBrightnessProvider);
    final t = AppLocalizations.of(context)!;
    final merchantAsync = ref.watch(merchantNotifierProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          t.merchantMoreMyQrCode,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        leading: IconButton(
          icon: Icon(LucideIcons.chevronLeft, color: AppColors.textPrimary, size: 22),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.of(context).pop();
            } else {
              context.go('/merchant/validate');
            }
          },
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: merchantAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(child: Text(t.merchantQrCodeLoadError)),
        data: (merchant) {
          // Le QR encode l'URL web intelligente contenant le `qr_token` Laravel
          // (`https://<domaine>/#/client/onboarding/join?code=<qr_token>`), afin
          // qu'un scan depuis l'appareil photo ouvre le web client tout en
          // restant compatible avec le scanner intégré.
          final restaurant = ref.watch(merchantAuthProvider).restaurant;
          final qrToken = restaurant?.qrToken ?? '';
          final qrData = QrLinkHelper.buildJoinUrl(qrToken);
          final shortCode = restaurant?.shortCode ?? '';
          final merchantName = merchant?.name ?? 'Votre Commerce';
          final merchantAddress = merchant?.address ?? '';
          final merchantPhone = merchant?.phone ?? '';

          return SingleChildScrollView(
            padding: const EdgeInsets.all(Sp.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.merchantQrCodeSubtitle,
                  style: AppTextStyles.caption().copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: Sp.md),

                // QR Code Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(Sp.lg),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: Rd.card20,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.textPrimary.withValues(alpha: 0.04),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      RepaintBoundary(
                        key: _qrBoundaryKey,
                        child: MivaQrCode(
                          data: qrData,
                          size: 210,
                          type: MivaQrType.merchant,
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      const SizedBox(height: Sp.md),
                      Text(
                        merchantName,
                        style: AppTextStyles.labelBold().copyWith(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t.merchantQrCodeScanToEarnLabel,
                        style: AppTextStyles.caption().copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Sp.md),

                // Download/Print/Share Row
                Row(
                  children: [
                    _buildActionButton(
                      icon: LucideIcons.fileDown,
                      label: 'PNG',
                      isLoading: _isProcessing,
                      onTap: () => _downloadPng(t, merchantName),
                    ),
                    _buildActionButton(
                      icon: LucideIcons.printer,
                      label: 'A4',
                      isLoading: _isProcessing,
                      onTap: () => _generatePdf(
                        t,
                        merchantName,
                        merchantAddress,
                        merchantPhone,
                        qrData,
                        shortCode,
                      ),
                    ),
                    _buildActionButton(
                      icon: LucideIcons.share,
                      label: t.merchantQrCodeShareButton,
                      isLoading: _isProcessing,
                      onTap: () => _shareQrWithImage(t, merchantName, qrData),
                    ),
                  ],
                ),
                const SizedBox(height: Sp.md),

                // CODE UNIQUE Section Card — alternative à taper à la main
                // quand le client ne peut pas scanner le QR.
                _buildSectionContainer(
                  title: t.merchantQrCodeUniqueCodeSection,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            shortCode.isEmpty ? '—' : shortCode,
                            style: AppTextStyles.mono().copyWith(
                              color: AppColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: Icon(LucideIcons.copy, color: AppColors.textSecondary, size: 20),
                          onPressed: shortCode.isEmpty
                              ? null
                              : () {
                                  Clipboard.setData(ClipboardData(text: shortCode));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(t.merchantQrCodeCodeCopiedToast)),
                                  );
                                },
                          constraints: const BoxConstraints(),
                          padding: EdgeInsets.zero,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Sp.md),

                // Statistiques Section Card
                _buildSectionContainer(
                  title: t.merchantDashboardTitle,
                  child: ref.watch(dashboardStatsProvider).when(
                        loading: () => Row(
                          children: [
                            _buildStatBox(value: '—', label: t.merchantQrCodeThisWeekLabel),
                            const SizedBox(width: Sp.xs),
                            _buildStatBox(value: '—', label: t.merchantQrCodeThisMonthLabel),
                            const SizedBox(width: Sp.xs),
                            _buildStatBox(value: '—', label: t.merchantQrCodeNewLabel),
                          ],
                        ),
                        error: (_, __) => Row(
                          children: [
                            _buildStatBox(value: '0', label: t.merchantQrCodeThisWeekLabel),
                            const SizedBox(width: Sp.xs),
                            _buildStatBox(value: '0', label: t.merchantQrCodeThisMonthLabel),
                            const SizedBox(width: Sp.xs),
                            _buildStatBox(value: '0', label: t.merchantQrCodeNewLabel),
                          ],
                        ),
                        data: (stats) => Row(
                          children: [
                            _buildStatBox(
                              value: stats.qrWeekCount.toString(),
                              label: t.merchantQrCodeThisWeekLabel,
                            ),
                            const SizedBox(width: Sp.xs),
                            _buildStatBox(
                              value: stats.qrMonthCount.toString(),
                              label: t.merchantQrCodeThisMonthLabel,
                            ),
                            const SizedBox(width: Sp.xs),
                            _buildStatBox(
                              value: stats.qrNewClientsCount.toString(),
                              label: t.merchantQrCodeNewLabel,
                            ),
                          ],
                        ),
                      ),
                ),
                const SizedBox(height: Sp.md),

                // Astuce Banner
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.merchantTint.withValues(alpha: 0.2),
                    borderRadius: Rd.card,
                  ),
                  child: ClipRRect(
                    borderRadius: Rd.card,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          child: Container(
                            width: 4,
                            color: AppColors.merchant,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(Sp.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.merchantQrCodeTipLabel,
                                style: AppTextStyles.caption().copyWith(
                                  color: AppColors.merchant,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: Sp.xs),
                              Text(
                                t.merchantQrCodeTipMessage,
                                style: AppTextStyles.bodyMd().copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Sp.xl),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isLoading = false,
  }) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: Rd.card,
          boxShadow: [
            BoxShadow(
              color: AppColors.textPrimary.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: InkWell(
          onTap: isLoading ? null : onTap,
          borderRadius: Rd.card,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  color: isLoading ? AppColors.textSecondary : AppColors.merchant,
                  size: 24,
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: AppTextStyles.labelBold().copyWith(
                    color: isLoading ? AppColors.textSecondary : AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionContainer({
    required String title,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Sp.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: Rd.card,
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTextStyles.caption().copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.bold,
              fontSize: 11,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: Sp.sm),
          child,
        ],
      ),
    );
  }

  Widget _buildStatBox({
    required String value,
    required String label,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: Sp.sm),
        decoration: BoxDecoration(
          color: AppColors.merchantTint.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: AppTextStyles.labelBold().copyWith(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppTextStyles.caption().copyWith(
                color: AppColors.textSecondary,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Capture optique ultra-nette du QR code affiché à l'écran en haute résolution (PNG).
  Future<Uint8List?> _captureQrImage() async {
    try {
      final boundary = _qrBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return null;
      // pixelRatio 4.0 pour une netteté d'impression haute définition
      final image = await boundary.toImage(pixelRatio: 4.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (e) {
      debugPrint('[QrCodeScreen] Erreur capture image QR: $e');
      return null;
    }
  }

  /// Téléchargement / sauvegarde du QR code stylisé en fichier PNG haute résolution.
  Future<void> _downloadPng(AppLocalizations t, String merchantName) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      final bytes = await _captureQrImage();
      if (bytes == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(t.exportFailedGeneric),
              backgroundColor: AppColors.danger,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          );
        }
        return;
      }

      final safeName = merchantName.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
      final fileName = 'mivafid_qrcode_$safeName.png';

      final xFile = XFile.fromData(
        bytes,
        mimeType: 'image/png',
        name: fileName,
      );

      final result = await Share.shareXFiles(
        [xFile],
        subject: 'QR Code $merchantName',
      );

      if (!mounted) return;
      if (result.status == ShareResultStatus.success ||
          result.status == ShareResultStatus.dismissed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t.merchantQrCodePngSavedToast),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } catch (e) {
      debugPrint('[QrCodeScreen] Erreur export PNG: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t.exportFailedGeneric),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  /// Génération d'une affiche comptoir au format A4 avec le QR code MivaFid stylisé "tel quel".
  Future<void> _generatePdf(
    AppLocalizations t,
    String name,
    String address,
    String phone,
    String qrData,
    String shortCode,
  ) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      final pngBytes = await _captureQrImage();
      final doc = pw.Document();

      final pw.Widget qrWidget = pngBytes != null
          ? pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: PdfColors.white,
                borderRadius: pw.BorderRadius.circular(22),
                border: pw.Border.all(color: PdfColors.grey300, width: 1.5),
              ),
              child: pw.Image(
                pw.MemoryImage(pngBytes),
                width: 270,
                height: 270,
              ),
            )
          : pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: qrData,
              width: 230,
              height: 230,
            );

      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.symmetric(horizontal: 48, vertical: 56),
          build: (ctx) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              // Haut de page : Marque & Enseigne
              pw.Column(
                children: [
                  pw.Text(
                    'MivaFid',
                    style: pw.TextStyle(
                      fontSize: 22,
                      fontWeight: pw.FontWeight.bold,
                      color: const PdfColor.fromInt(0xFF7C3AED),
                    ),
                  ),
                  pw.SizedBox(height: 18),
                  pw.Text(
                    name,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      fontSize: 30,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.black,
                    ),
                  ),
                  pw.SizedBox(height: 10),
                  pw.Text(
                    t.merchantQrCodePdfScanMessage,
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(
                      fontSize: 16,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),

              // Centre : QR Code stylisé "tel quel"
              pw.Column(
                children: [
                  qrWidget,
                  if (shortCode.isNotEmpty) ...[
                    pw.SizedBox(height: 18),
                    pw.Text(
                      'Code direct : $shortCode',
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        letterSpacing: 2,
                        color: PdfColors.grey800,
                      ),
                    ),
                  ],
                ],
              ),

              // Bas de page : Coordonnées & signature
              pw.Column(
                children: [
                  if (address.isNotEmpty || phone.isNotEmpty) ...[
                    pw.Divider(color: PdfColors.grey300),
                    pw.SizedBox(height: 8),
                    if (address.isNotEmpty)
                      pw.Text(
                        address,
                        style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                      ),
                    if (phone.isNotEmpty)
                      pw.Text(
                        phone,
                        style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                      ),
                    pw.SizedBox(height: 10),
                  ],
                  pw.Text(
                    t.merchantQrCodePdfPoweredBy,
                    style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey500),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

      final safeName = name.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
      try {
        await Printing.layoutPdf(
          onLayout: (PdfPageFormat format) async => doc.save(),
          name: 'mivafid-comptoir-$safeName-a4.pdf',
          format: PdfPageFormat.a4,
        );
      } catch (_) {
        await Printing.sharePdf(
          bytes: await doc.save(),
          filename: 'mivafid-comptoir-$safeName-a4.pdf',
        );
      }
    } catch (e) {
      debugPrint('[QrCodeScreen] Erreur génération PDF A4: $e');
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  /// Partage du QR code avec l'image PNG directement attachée et le message d'invitation.
  Future<void> _shareQrWithImage(AppLocalizations t, String name, String qrData) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    final text = t.merchantQrCodeWhatsappShareMessage(name, qrData);
    final safeName = name.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');

    try {
      final bytes = await _captureQrImage();
      if (bytes != null) {
        final xFile = XFile.fromData(
          bytes,
          mimeType: 'image/png',
          name: 'qrcode_${safeName}_mivafid.png',
        );

        await Share.shareXFiles(
          [xFile],
          text: text,
          subject: 'QR Code $name - MivaFid',
        );
        return;
      }

      // Si capture non disponible, partage texte direct
      await Share.share(text);
    } catch (e) {
      debugPrint('[QrCodeScreen] Erreur partage QR: $e');
      final msg = Uri.encodeComponent(text);
      final url = Uri.parse('https://wa.me/?text=$msg');
      if (await canLaunchUrl(url)) await launchUrl(url);
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }
}
