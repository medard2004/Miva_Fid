import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import '../../../core/services/app_notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/managed_qr_code.dart';
import '../services/file_export_helper.dart';
import '../services/qr_pdf_batch_service.dart';

/// Feuille d'export A5 prête au clic : Imprimer, Enregistrer en PDF ou en Image PNG.
class QrExportSheet extends StatefulWidget {
  const QrExportSheet({
    super.key,
    required this.qrCodes,
    this.layout = QrPrintLayout.standDisplayA5,
    this.fileBaseName = 'Affiche_A5_MivaFid',
  });

  final List<ManagedQrCode> qrCodes;
  final QrPrintLayout layout;
  final String fileBaseName;

  static Future<void> show(
    BuildContext context, {
    required List<ManagedQrCode> qrCodes,
    QrPrintLayout layout = QrPrintLayout.standDisplayA5,
    String fileBaseName = 'Affiche_A5_MivaFid',
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (_) => QrExportSheet(
        qrCodes: qrCodes,
        layout: layout,
        fileBaseName: fileBaseName,
      ),
    );
  }

  @override
  State<QrExportSheet> createState() => _QrExportSheetState();
}

class _QrExportSheetState extends State<QrExportSheet> {
  Uint8List? _pdfBytes;
  String? _error;
  bool _exportingPng = false;

  @override
  void initState() {
    super.initState();
    _preparePdf();
  }

  Future<void> _preparePdf() async {
    try {
      final bytes = await QrPdfBatchService.generateBatchPdf(
        qrCodes: widget.qrCodes,
        layout: widget.layout,
        batchTitle: widget.fileBaseName,
      );
      if (mounted) {
        setState(() => _pdfBytes = bytes);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    }
  }

  Future<void> _printPdf() async {
    final bytes = _pdfBytes;
    if (bytes == null) return;
    try {
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat _) async => bytes,
        name: '${widget.fileBaseName}.pdf',
      );
    } catch (e) {
      if (mounted) {
        AppNotificationService.showError(
          'Impossible d\'ouvrir l\'impression : $e',
          context: context,
        );
      }
    }
  }

  Future<void> _savePdf() async {
    final bytes = _pdfBytes;
    if (bytes == null) return;
    try {
      await Printing.sharePdf(
        bytes: bytes,
        filename: '${widget.fileBaseName}.pdf',
      );
    } catch (e) {
      if (mounted) {
        AppNotificationService.showError(
          'Impossible d\'enregistrer le PDF : $e',
          context: context,
        );
      }
    }
  }

  Future<void> _saveImages() async {
    final bytes = _pdfBytes;
    if (bytes == null || _exportingPng) return;
    setState(() => _exportingPng = true);
    try {
      final pages = await QrPdfBatchService.rasterizeToPngPages(bytes);
      final files = <(String, Uint8List)>[
        for (int i = 0; i < pages.length; i++)
          (
            pages.length == 1
                ? '${widget.fileBaseName}.png'
                : '${widget.fileBaseName}_${i + 1}.png',
            pages[i],
          ),
      ];
      await FileExportHelper.exportPngFiles(files);
      if (mounted) {
        AppNotificationService.showSuccess(
          pages.length == 1
              ? 'Image A5 exportée !'
              : '${pages.length} images A5 exportées !',
          context: context,
        );
      }
    } catch (e) {
      if (mounted) {
        AppNotificationService.showError(
          'Erreur lors de l\'export image : $e',
          context: context,
        );
      }
    } finally {
      if (mounted) setState(() => _exportingPng = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.qrCodes.length;

    return Container(
      padding: EdgeInsets.fromLTRB(
        Sp.md,
        Sp.md,
        Sp.md,
        MediaQuery.of(context).padding.bottom + Sp.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: Sp.md),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  LucideIcons.printer,
                  color: Color(0xFF7C3AED),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      count == 1
                          ? 'Exporter l\'affiche A5'
                          : 'Exporter $count affiches A5',
                      style: AppTextStyles.labelBold().copyWith(fontSize: 16),
                    ),
                    Text(
                      'Format HD prêt à imprimer ou partager',
                      style: AppTextStyles.caption().copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(LucideIcons.x, color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: Sp.lg),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: Sp.md),
              child: Text(
                'Erreur de génération : $_error',
                style: TextStyle(color: AppColors.danger, fontSize: 13),
              ),
            )
          else if (_pdfBytes == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                children: [
                  const CircularProgressIndicator(color: Color(0xFF7C3AED)),
                  const SizedBox(height: 12),
                  Text(
                    'Préparation des affiches A5 HD…',
                    style: AppTextStyles.caption().copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: _printPdf,
                icon: const Icon(LucideIcons.printer, size: 18),
                label: const Text('Imprimer / Aperçu PDF (A5)'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF7C3AED),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: _savePdf,
                      icon: const Icon(LucideIcons.fileDown, size: 17),
                      label: const Text('PDF'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF7C3AED),
                        side: const BorderSide(color: Color(0xFF7C3AED)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: _exportingPng ? null : _saveImages,
                      icon: _exportingPng
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(LucideIcons.image, size: 17),
                      label: Text(_exportingPng ? 'Export…' : 'Image PNG'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
