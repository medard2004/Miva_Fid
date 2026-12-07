import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Service de rendu haute définition des QR codes MivaFid au format image PNG.
/// Reproduit au pixel près le design de [MivaQrCode] (Modules ronds, Yeux ronds, Logo central squircle).
class QrImageRenderer {
  static ui.Image? _cachedLogoImage;

  /// Charge l'icône logo MivaFid en mémoire pour les compositions graphiques.
  static Future<ui.Image?> _loadLogoImage({
    String assetPath = 'assets/images/logo_mivaFid_icon.png',
  }) async {
    if (_cachedLogoImage != null) return _cachedLogoImage;
    try {
      final byteData = await rootBundle.load(assetPath);
      final bytes = byteData.buffer.asUint8List();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      _cachedLogoImage = frame.image;
      return _cachedLogoImage;
    } catch (e) {
      debugPrint('[QrImageRenderer] Impossible de charger le logo ($assetPath): $e');
      return null;
    }
  }

  /// Rend un QR code MivaFid complet haute définition (ex: 800x800 px) sous forme de bytes PNG.
  static Future<Uint8List?> renderQrToPngBytes({
    required String data,
    double outputDimension = 800,
    Color qrColor = const Color(0xFF000000),
    Color backgroundColor = const Color(0xFFFFFFFF),
    Color badgeBackgroundColor = const Color(0xFF0F1117),
    bool includeCentralLogo = true,
  }) async {
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final size = Size(outputDimension, outputDimension);

      // 1. Fond blanc pur avec coins arrondis
      final bgPaint = Paint()..color = backgroundColor;
      final cardRRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height),
        Radius.circular(outputDimension * 0.10),
      );
      canvas.drawRRect(cardRRect, bgPaint);

      // 2. Marge interne
      final padding = outputDimension * 0.06;
      final qrSize = outputDimension - (padding * 2);

      // 3. Dessin des modules et repères QR (QrPainter officiel)
      final painter = QrPainter(
        data: data,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.H,
        eyeStyle: QrEyeStyle(
          eyeShape: QrEyeShape.circle,
          color: qrColor,
        ),
        dataModuleStyle: QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.circle,
          color: qrColor,
        ),
        gapless: true,
      );

      canvas.save();
      canvas.translate(padding, padding);
      painter.paint(canvas, Size(qrSize, qrSize));
      canvas.restore();

      // 4. Pastille centrale avec logo MivaFid (Neo-fintech squircle)
      if (includeCentralLogo) {
        final badgeSize = outputDimension * 0.23;
        final badgeRadius = badgeSize * 0.32;
        final badgeCenter = Offset(outputDimension / 2, outputDimension / 2);
        final badgeRect = Rect.fromCenter(
          center: badgeCenter,
          width: badgeSize,
          height: badgeSize,
        );
        final badgeRRect = RRect.fromRectAndRadius(
          badgeRect,
          Radius.circular(badgeRadius),
        );

        // Ombre douce sous la pastille
        final shadowPaint = Paint()
          ..color = Colors.black.withValues(alpha: 0.15)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
        canvas.drawRRect(badgeRRect.shift(const Offset(0, 3)), shadowPaint);

        // Fond noir de la pastille centrale (contraste optimal pour le logo)
        final badgePaint = Paint()..color = badgeBackgroundColor;
        canvas.drawRRect(badgeRRect, badgePaint);

        // Bordure subtile de la pastille
        final borderPaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0;
        canvas.drawRRect(badgeRRect, borderPaint);

        // Dessin du logo MivaFid au centre
        final logoImage = await _loadLogoImage();
        if (logoImage != null) {
          final logoTargetSize = badgeSize * 0.72;
          final logoRect = Rect.fromCenter(
            center: badgeCenter,
            width: logoTargetSize,
            height: logoTargetSize,
          );

          final srcRect = Rect.fromLTWH(
            0,
            0,
            logoImage.width.toDouble(),
            logoImage.height.toDouble(),
          );

          canvas.save();
          // Clip squircle pour protéger le contour
          canvas.clipRRect(
            RRect.fromRectAndRadius(
              badgeRect.deflate(2),
              Radius.circular(badgeRadius * 0.85),
            ),
          );
          canvas.drawImageRect(logoImage, srcRect, logoRect, Paint());
          canvas.restore();
        }
      }

      final picture = recorder.endRecording();
      final image = await picture.toImage(
        outputDimension.toInt(),
        outputDimension.toInt(),
      );
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (e) {
      debugPrint('[QrImageRenderer] Erreur rendu QR HD: $e');
      return null;
    }
  }
}
