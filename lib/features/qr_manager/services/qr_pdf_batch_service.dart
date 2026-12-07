import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/managed_qr_code.dart';
import 'qr_image_renderer.dart';

/// Style d'impression de lot de QR codes.
enum QrPrintLayout {
  /// Affiche / Présentoir individuel A5 HD (1 QR par page, sans ID imprimé).
  standDisplayA5,

  /// Planche de 12 stickers par page A4 (3 colonnes x 4 lignes).
  stickersGrid12,

  /// Planche de 24 stickers par page A4 (4 colonnes x 6 lignes).
  stickersGrid24;

  String get label {
    switch (this) {
      case QrPrintLayout.standDisplayA5:
        return 'Affiche A5 HD — 1 QR par page (Recommandé)';
      case QrPrintLayout.stickersGrid12:
        return 'Planche A4 — 12 Stickers (65 x 65 mm)';
      case QrPrintLayout.stickersGrid24:
        return 'Planche A4 — 24 Stickers (45 x 45 mm)';
    }
  }
}

/// Service pour générer et imprimer des séries de QR codes physiques MivaFid en PDF.
class QrPdfBatchService {
  static Uint8List? _cachedLogoBytes;
  static pw.ThemeData? _cachedTheme;

  static Future<Uint8List?> _loadBrandLogo() async {
    if (_cachedLogoBytes != null) return _cachedLogoBytes;
    try {
      final data = await rootBundle.load('assets/images/logo_mivaFid_icon.png');
      _cachedLogoBytes = data.buffer.asUint8List();
      return _cachedLogoBytes;
    } catch (_) {
      return null;
    }
  }

  static Future<pw.ThemeData?> _loadTheme() async {
    if (_cachedTheme != null) return _cachedTheme;
    try {
      final fonts = await Future.wait([
        PdfGoogleFonts.plusJakartaSansRegular(),
        PdfGoogleFonts.plusJakartaSansBold(),
      ]).timeout(const Duration(milliseconds: 1500));
      _cachedTheme = pw.ThemeData.withFont(base: fonts[0], bold: fonts[1]);
      return _cachedTheme;
    } catch (_) {
      return null;
    }
  }

  /// Génère le document PDF complet pour une liste de [ManagedQrCode].
  static Future<Uint8List> generateBatchPdf({
    required List<ManagedQrCode> qrCodes,
    QrPrintLayout layout = QrPrintLayout.standDisplayA5,
    String? batchTitle,
  }) async {
    final themeFuture = _loadTheme();
    final logoFuture = _loadBrandLogo();
    final qrDimension = layout == QrPrintLayout.standDisplayA5 ? 1024.0 : 560.0;

    // Rendu haute définition en parallèle de tous les QR codes en PNG
    final renderedList = await Future.wait(
      qrCodes.map((item) async {
        final bytes = await QrImageRenderer.renderQrToPngBytes(
          data: item.buildRedirectUrl(),
          outputDimension: qrDimension,
        );
        return MapEntry(item.code, bytes);
      }),
    );

    final qrImages = <String, Uint8List>{
      for (final entry in renderedList)
        if (entry.value != null) entry.key: entry.value!,
    };

    final theme = await themeFuture;
    final logoBytes = await logoFuture;
    final pdf = pw.Document(theme: theme);

    switch (layout) {
      case QrPrintLayout.standDisplayA5:
        _buildStandDisplays(
          pdf: pdf,
          qrCodes: qrCodes,
          qrImages: qrImages,
          logoBytes: logoBytes,
        );
        break;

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
    }

    return pdf.save();
  }

  /// Construit les planches de stickers (sans ID imprimé).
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
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'MivaFid — Planche de QR Codes',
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

  /// Sticker individuel sans ID imprimé.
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
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text(
                'Miva',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: const PdfColor.fromInt(0xFF111827),
                ),
              ),
              pw.Text(
                'fid',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: mivaPurple,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 6),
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
          pw.SizedBox(height: 6),
          pw.Text(
            qr.merchantName?.isNotEmpty == true
                ? qr.merchantName!
                : 'Carte de fidélité',
            maxLines: 1,
            overflow: pw.TextOverflow.clip,
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey800,
            ),
          ),
        ],
      ),
    );
  }

  /// Construit 1 affiche A5 HD par QR code, inspirée du visuel officiel Mivafid
  /// (logo, QR encadré, appel à l'action et process en 3 étapes, sans ID imprimé).
  static void _buildStandDisplays({
    required pw.Document pdf,
    required List<ManagedQrCode> qrCodes,
    required Map<String, Uint8List> qrImages,
    Uint8List? logoBytes,
  }) {
    const mivaPurple = PdfColor.fromInt(0xFF7C3AED);
    const mivaSoftPurple = PdfColor.fromInt(0xFFEDE9FE);
    const mivaDark = PdfColor.fromInt(0xFF111827);
    const mivaMuted = PdfColor.fromInt(0xFF374151);

    final logoImg = logoBytes != null ? pw.MemoryImage(logoBytes) : null;

    for (final qr in qrCodes) {
      final img = qrImages[qr.code];
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a5,
          margin: pw.EdgeInsets.zero,
          build: (ctx) {
            final pageW = PdfPageFormat.a5.width;
            final pageH = PdfPageFormat.a5.height;

            return pw.Stack(
              children: [
                // Fond blanc + rubans décoratifs haut-gauche et bas-droite
                pw.Positioned.fill(
                  child: pw.CustomPaint(
                    size: PdfPoint(pageW, pageH),
                    painter: (PdfGraphics canvas, PdfPoint size) {
                      canvas
                        ..setFillColor(PdfColors.white)
                        ..drawRect(0, 0, size.x, size.y)
                        ..fillPath();

                      // Ruban doux haut-gauche
                      canvas
                        ..setFillColor(mivaSoftPurple)
                        ..moveTo(0, size.y)
                        ..lineTo(size.x * 0.42, size.y)
                        ..curveTo(
                          size.x * 0.28,
                          size.y * 0.90,
                          size.x * 0.12,
                          size.y * 0.84,
                          0,
                          size.y * 0.81,
                        )
                        ..closePath()
                        ..fillPath();

                      // Ruban violet haut-gauche
                      canvas
                        ..setFillColor(mivaPurple)
                        ..moveTo(0, size.y)
                        ..lineTo(size.x * 0.27, size.y)
                        ..curveTo(
                          size.x * 0.17,
                          size.y * 0.93,
                          size.x * 0.08,
                          size.y * 0.89,
                          0,
                          size.y * 0.87,
                        )
                        ..closePath()
                        ..fillPath();

                      // Ruban doux bas-droite
                      canvas
                        ..setFillColor(mivaSoftPurple)
                        ..moveTo(size.x, 0)
                        ..lineTo(size.x * 0.48, 0)
                        ..curveTo(
                          size.x * 0.66,
                          size.y * 0.06,
                          size.x * 0.84,
                          size.y * 0.11,
                          size.x,
                          size.y * 0.15,
                        )
                        ..closePath()
                        ..fillPath();

                      // Ruban violet bas-droite
                      canvas
                        ..setFillColor(mivaPurple)
                        ..moveTo(size.x, 0)
                        ..lineTo(size.x * 0.60, 0)
                        ..curveTo(
                          size.x * 0.76,
                          size.y * 0.04,
                          size.x * 0.89,
                          size.y * 0.07,
                          size.x,
                          size.y * 0.10,
                        )
                        ..closePath()
                        ..fillPath();
                    },
                  ),
                ),

                // Contenu principal centré et aéré
                pw.Padding(
                  padding: const pw.EdgeInsets.fromLTRB(28, 30, 28, 34),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      // 1. Logo noir + Wordmark Mivafid
                      pw.Column(
                        children: [
                          if (logoImg != null)
                            pw.Container(
                              width: 56,
                              height: 56,
                              padding: const pw.EdgeInsets.all(8),
                              decoration: pw.BoxDecoration(
                                color: const PdfColor.fromInt(0xFF0F1117),
                                borderRadius: pw.BorderRadius.circular(14),
                              ),
                              child: pw.Image(logoImg, fit: pw.BoxFit.contain),
                            ),
                          pw.SizedBox(height: 6),
                          pw.RichText(
                            text: pw.TextSpan(
                              children: [
                                pw.TextSpan(
                                  text: 'Miva',
                                  style: pw.TextStyle(
                                    fontSize: 30,
                                    fontWeight: pw.FontWeight.bold,
                                    color: mivaDark,
                                  ),
                                ),
                                pw.TextSpan(
                                  text: 'fid',
                                  style: pw.TextStyle(
                                    fontSize: 30,
                                    fontWeight: pw.FontWeight.bold,
                                    color: mivaPurple,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      // 2. QR Code HD encadré par 4 coins violets
                      pw.SizedBox(
                        width: 224,
                        height: 224,
                        child: pw.Stack(
                          alignment: pw.Alignment.center,
                          children: [
                            pw.CustomPaint(
                              size: const PdfPoint(224, 224),
                              painter: (PdfGraphics canvas, PdfPoint size) {
                                const cLen = 30.0;
                                const pad = 4.0;
                                canvas
                                  ..setStrokeColor(mivaPurple)
                                  ..setLineWidth(4.5);

                                // Haut-gauche
                                canvas
                                  ..moveTo(pad, size.y - pad - cLen)
                                  ..lineTo(pad, size.y - pad)
                                  ..lineTo(pad + cLen, size.y - pad)
                                  ..strokePath();
                                // Haut-droite
                                canvas
                                  ..moveTo(size.x - pad - cLen, size.y - pad)
                                  ..lineTo(size.x - pad, size.y - pad)
                                  ..lineTo(size.x - pad, size.y - pad - cLen)
                                  ..strokePath();
                                // Bas-gauche
                                canvas
                                  ..moveTo(pad, pad + cLen)
                                  ..lineTo(pad, pad)
                                  ..lineTo(pad + cLen, pad)
                                  ..strokePath();
                                // Bas-droite
                                canvas
                                  ..moveTo(size.x - pad - cLen, pad)
                                  ..lineTo(size.x - pad, pad)
                                  ..lineTo(size.x - pad, pad + cLen)
                                  ..strokePath();
                              },
                            ),
                            if (img != null)
                              pw.Image(
                                pw.MemoryImage(img),
                                width: 196,
                                height: 196,
                              )
                            else
                              pw.BarcodeWidget(
                                barcode: pw.Barcode.qrCode(),
                                data: qr.buildRedirectUrl(),
                                width: 184,
                                height: 184,
                              ),
                          ],
                        ),
                      ),

                      // 3. Appel à l'action
                      pw.Column(
                        children: [
                          pw.Text(
                            'SCANNEZ LE QR CODE',
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(
                              fontSize: 16,
                              fontWeight: pw.FontWeight.bold,
                              color: mivaDark,
                              letterSpacing: 0.6,
                            ),
                          ),
                          pw.SizedBox(height: 4),
                          pw.RichText(
                            textAlign: pw.TextAlign.center,
                            text: pw.TextSpan(
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                                color: mivaDark,
                              ),
                              children: const [
                                pw.TextSpan(
                                  text: 'POUR ACCÉDER À VOTRE ',
                                ),
                                pw.TextSpan(
                                  text: 'CARTE DE FIDÉLITÉ',
                                  style: pw.TextStyle(color: mivaPurple),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      // 4. Process en 3 étapes simples
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _buildProcessStep(
                            label: 'Cumulez\ndes points',
                            iconType: _A5StepIcon.gift,
                            purple: mivaPurple,
                            textColor: mivaMuted,
                          ),
                          pw.Container(
                            width: 1,
                            height: 44,
                            color: mivaPurple.shade(0.35),
                          ),
                          _buildProcessStep(
                            label: 'Profitez\nd\'avantages',
                            iconType: _A5StepIcon.star,
                            purple: mivaPurple,
                            textColor: mivaMuted,
                          ),
                          pw.Container(
                            width: 1,
                            height: 44,
                            color: mivaPurple.shade(0.35),
                          ),
                          _buildProcessStep(
                            label: 'Soyez\nrécompensé',
                            iconType: _A5StepIcon.crown,
                            purple: mivaPurple,
                            textColor: mivaMuted,
                          ),
                        ],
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

  static pw.Widget _buildProcessStep({
    required String label,
    required _A5StepIcon iconType,
    required PdfColor purple,
    required PdfColor textColor,
  }) {
    return pw.SizedBox(
      width: 96,
      child: pw.Column(
        children: [
          pw.CustomPaint(
            size: const PdfPoint(24, 24),
            painter: (PdfGraphics canvas, PdfPoint size) {
              canvas
                ..setFillColor(purple)
                ..setStrokeColor(purple)
                ..setLineWidth(1.5);

              switch (iconType) {
                case _A5StepIcon.gift:
                  // Boîte cadeau simple
                  canvas
                    ..drawRect(4, 2, 16, 10)
                    ..fillPath()
                    ..drawRect(2.5, 12.5, 19, 4)
                    ..fillPath()
                    ..setStrokeColor(PdfColors.white)
                    ..setLineWidth(1.8)
                    ..moveTo(12, 2)
                    ..lineTo(12, 16.5)
                    ..strokePath()
                    ..setStrokeColor(purple)
                    ..setLineWidth(1.8)
                    ..drawEllipse(9.2, 18.5, 2.6, 2)
                    ..strokePath()
                    ..drawEllipse(14.8, 18.5, 2.6, 2)
                    ..strokePath();
                  break;

                case _A5StepIcon.star:
                  // Étoile 5 branches
                  canvas
                    ..moveTo(12, 23)
                    ..lineTo(15.1, 15.8)
                    ..lineTo(23, 15.0)
                    ..lineTo(17.0, 9.8)
                    ..lineTo(18.8, 2.0)
                    ..lineTo(12, 6.1)
                    ..lineTo(5.2, 2.0)
                    ..lineTo(7.0, 9.8)
                    ..lineTo(1.0, 15.0)
                    ..lineTo(8.9, 15.8)
                    ..closePath()
                    ..fillPath();
                  break;

                case _A5StepIcon.crown:
                  // Couronne simple
                  canvas
                    ..moveTo(3, 5)
                    ..lineTo(21, 5)
                    ..lineTo(22.5, 17)
                    ..lineTo(16.5, 11.5)
                    ..lineTo(12, 19.5)
                    ..lineTo(7.5, 11.5)
                    ..lineTo(1.5, 17)
                    ..closePath()
                    ..fillPath()
                    ..drawRect(3, 2, 18, 2.2)
                    ..fillPath();
                  break;
              }
            },
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            label,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: 9.5,
              fontWeight: pw.FontWeight.bold,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  /// Convertit chaque page d'un PDF généré en image PNG haute définition.
  static Future<List<Uint8List>> rasterizeToPngPages(
    Uint8List pdfBytes, {
    double dpi = 220,
  }) async {
    final pages = <Uint8List>[];
    await for (final page in Printing.raster(pdfBytes, dpi: dpi)) {
      pages.add(await page.toPng());
    }
    return pages;
  }

  /// Déclenche directement le dialogue d'impression ou de partage système.
  static Future<void> printOrShare({
    required List<ManagedQrCode> qrCodes,
    QrPrintLayout layout = QrPrintLayout.standDisplayA5,
    String? batchTitle,
  }) async {
    final pdfBytes = await generateBatchPdf(
      qrCodes: qrCodes,
      layout: layout,
      batchTitle: batchTitle,
    );
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdfBytes,
      name: '${batchTitle ?? "Affiches_A5_MivaFid"}.pdf',
    );
  }
}

enum _A5StepIcon { gift, star, crown }
