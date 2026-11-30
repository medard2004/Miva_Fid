import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/managed_qr_code.dart';
import 'qr_image_renderer.dart';

/// Style d'impression de lot de QR codes.
enum QrPrintLayout {
  /// Planche de 12 stickers par page A4 (3 colonnes x 4 lignes) - Idéal autocollants comptoir / tables.
  stickersGrid12,

  /// Planche de 24 stickers par page A4 (4 colonnes x 6 lignes) - Petit format adhésif.
  stickersGrid24,

  /// Chevalet / Présentoir de comptoir individuel A5 (2 par page).
  standDisplayA5;

  String get label {
    switch (this) {
      case QrPrintLayout.stickersGrid12:
        return 'Planche A4 — 12 Stickers (65 x 65 mm)';
      case QrPrintLayout.stickersGrid24:
        return 'Planche A4 — 24 Stickers (45 x 45 mm)';
      case QrPrintLayout.standDisplayA5:
        return 'Présentoirs de comptoir — Format A5';
    }
  }
}

/// Service pour générer et imprimer des séries de QR codes physiques MivaFid en PDF.
class QrPdfBatchService {
  /// Génère le document PDF complet pour une liste de [ManagedQrCode].
  static Future<Uint8List> generateBatchPdf({
    required List<ManagedQrCode> qrCodes,
    QrPrintLayout layout = QrPrintLayout.stickersGrid12,
    String? batchTitle,
  }) async {
    final pdf = pw.Document();

    // Rendu haute fidélité préalable de tous les QR codes en PNG
    final qrImages = <String, Uint8List>{};
    for (final item in qrCodes) {
      final redirectUrl = item.buildRedirectUrl();
      final bytes = await QrImageRenderer.renderQrToPngBytes(
        data: redirectUrl,
        outputDimension: 500,
      );
      if (bytes != null) {
        qrImages[item.code] = bytes;
      }
    }

    switch (layout) {
      case QrPrintLayout.stickersGrid12:
        _buildStickersGrid(
          pdf: pdf,
          qrCodes: qrCodes,
          qrImages: qrImages,
          columns: 3,
          rows: 4,
          batchTitle: batchTitle,
        );
        break;

      case QrPrintLayout.stickersGrid24:
        _buildStickersGrid(
          pdf: pdf,
          qrCodes: qrCodes,
          qrImages: qrImages,
          columns: 4,
          rows: 6,
          batchTitle: batchTitle,
        );
        break;

      case QrPrintLayout.standDisplayA5:
        _buildStandDisplays(
          pdf: pdf,
          qrCodes: qrCodes,
          qrImages: qrImages,
          batchTitle: batchTitle,
        );
        break;
    }

    return pdf.save();
  }

  /// Construit les pages de planches de stickers sous forme de grille.
  static void _buildStickersGrid({
    required pw.Document pdf,
    required List<ManagedQrCode> qrCodes,
    required Map<String, Uint8List> qrImages,
    required int columns,
    required int rows,
    String? batchTitle,
  }) {
    final perPage = columns * rows;
    final totalPages = (qrCodes.length / perPage).ceil();

    const mivaPurple = PdfColor.fromInt(0xFF7C3AED);

    for (int pageIdx = 0; pageIdx < totalPages; pageIdx++) {
      final startIndex = pageIdx * perPage;
      final endIndex = (startIndex + perPage).clamp(0, qrCodes.length);
      final pageItems = qrCodes.sublist(startIndex, endIndex);

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          build: (ctx) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                // En-tête discret de la planche
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'MivaFid — Planche de QR Codes Pré-imprimés',
                      style: pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey600,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      '${batchTitle ?? "Lot"} • Page ${pageIdx + 1} / $totalPages',
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey500),
                    ),
                  ],
                ),
                pw.SizedBox(height: 10),

                // Grille de stickers
                pw.Expanded(
                  child: pw.GridView(
                    crossAxisCount: columns,
                    childAspectRatio: 0.85,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    children: [
                      for (final qr in pageItems)
                        _buildSingleSticker(
                          qr: qr,
                          imageBytes: qrImages[qr.code],
                          mivaPurple: mivaPurple,
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      );
    }
  }

  /// Sticker individuel avec design officiel, cadre arrondi et code court.
  static pw.Widget _buildSingleSticker({
    required ManagedQrCode qr,
    required Uint8List? imageBytes,
    required PdfColor mivaPurple,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(14),
        border: pw.Border.all(color: PdfColors.grey300, width: 0.8),
      ),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          // Marque MivaFid
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Container(
                width: 6,
                height: 6,
                decoration: pw.BoxDecoration(
                  color: mivaPurple,
                  shape: pw.BoxShape.circle,
                ),
              ),
              pw.SizedBox(width: 4),
              pw.Text(
                'MivaFid',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: mivaPurple,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 6),

          // QR Code haute fidélité
          if (imageBytes != null)
            pw.Expanded(
              child: pw.Center(
                child: pw.Image(
                  pw.MemoryImage(imageBytes),
                  fit: pw.BoxFit.contain,
                ),
              ),
            )
          else
            pw.Expanded(
              child: pw.Center(
                child: pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: qr.buildRedirectUrl(),
                  width: 90,
                  height: 90,
                ),
              ),
            ),

          pw.SizedBox(height: 4),

          // Code court lisible imprimé
          pw.Text(
            qr.code,
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.black,
              letterSpacing: 1.0,
            ),
          ),
          pw.SizedBox(height: 2),

          // Légende
          pw.Text(
            qr.merchantName?.isNotEmpty == true
                ? qr.merchantName!
                : 'Scannez pour rejoindre',
            maxLines: 1,
            overflow: pw.TextOverflow.clip,
            style: const pw.TextStyle(
              fontSize: 7.5,
              color: PdfColors.grey700,
            ),
          ),
        ],
      ),
    );
  }

  /// Construit les présentoirs de comptoir format A5.
  static void _buildStandDisplays({
    required pw.Document pdf,
    required List<ManagedQrCode> qrCodes,
    required Map<String, Uint8List> qrImages,
    String? batchTitle,
  }) {
    const mivaPurple = PdfColor.fromInt(0xFF7C3AED);

    for (final qr in qrCodes) {
      final img = qrImages[qr.code];
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a5,
          margin: const pw.EdgeInsets.all(32),
          build: (ctx) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                // Haut : Titre & Logo
                pw.Column(
                  children: [
                    pw.Text(
                      'MivaFid',
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                        color: mivaPurple,
                      ),
                    ),
                    pw.SizedBox(height: 12),
                    pw.Text(
                      qr.merchantName?.isNotEmpty == true
                          ? qr.merchantName!
                          : 'Votre Fidélité Récompensée',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.black,
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Text(
                      'Scannez ce QR code avec votre appareil photo pour profiter de votre programme',
                      textAlign: pw.TextAlign.center,
                      style: const pw.TextStyle(
                        fontSize: 11,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),

                // Milieu : Grand QR Code HD
                pw.Container(
                  padding: const pw.EdgeInsets.all(14),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.white,
                    borderRadius: pw.BorderRadius.circular(20),
                    border: pw.Border.all(color: PdfColors.grey300, width: 1.5),
                  ),
                  child: img != null
                      ? pw.Image(pw.MemoryImage(img), width: 190, height: 190)
                      : pw.BarcodeWidget(
                          barcode: pw.Barcode.qrCode(),
                          data: qr.buildRedirectUrl(),
                          width: 170,
                          height: 170,
                        ),
                ),

                // Bas : Code court & instructions
                pw.Column(
                  children: [
                    pw.Text(
                      qr.code,
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.black,
                        letterSpacing: 1.5,
                      ),
                    ),
                    if (qr.locationLabel?.isNotEmpty == true) ...[
                      pw.SizedBox(height: 4),
                      pw.Text(
                        qr.locationLabel!,
                        style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
                      ),
                    ],
                    pw.SizedBox(height: 8),
                    pw.Text(
                      'Sans téléchargement obligatoire • Prêt en 5 secondes',
                      style: pw.TextStyle(
                        fontSize: 9,
                        color: mivaPurple,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      );
    }
  }

  /// Déclenche directement le dialogue d'impression ou de partage système.
  static Future<void> printOrShare({
    required List<ManagedQrCode> qrCodes,
    QrPrintLayout layout = QrPrintLayout.stickersGrid12,
    String? batchTitle,
  }) async {
    final pdfBytes = await generateBatchPdf(
      qrCodes: qrCodes,
      layout: layout,
      batchTitle: batchTitle,
    );
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdfBytes,
      name: '${batchTitle ?? "Planche_QR_MivaFid"}.pdf',
    );
  }
}
