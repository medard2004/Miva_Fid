import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Type d'usage du QR code, déterminant sa palette de couleurs et son identité.
enum MivaQrType {
  /// QR code marchand / comptoir pour rejoindre le programme (Violet électrique).
  merchant,

  /// QR code de récompense débloquée / coupon à valider à la caisse (Or ambré).
  reward,

  /// QR code carte client pour cumuler des points / tampons (Indigo ou couleur du commerce).
  clientCard,

  /// QR code parrainage pour inviter des proches (Vert émeraude).
  referral,

  /// QR code de téléchargement ou lien direct (Bleu océan).
  download,
}

/// Widget universel et stylisé de QR code MivaFid — Style "Neo-Fintech Squircle".
///
/// Caractéristiques de design :
/// - Modules de données en points ronds doux (`QrDataModuleShape.circle`).
/// - Repères angulaires (yeux) en cercles concentriques harmonieux (`QrEyeShape.circle`).
/// - Pastille centrale squircle avec le logo MivaFid et micro-ombre douce.
/// - Niveau de correction d'erreur `QrErrorCorrectLevel.H` (tolère jusqu'à 30% d'obstruction
///   sans aucune altération de lisibilité pour les scanners et caméras).
/// - Plaque de fond blanche pure pour un contraste optique maximal.
class MivaQrCode extends StatelessWidget {
  /// Données brutes ou URL encodées dans le QR code.
  final String data;

  /// Type de QR code déterminant la couleur thématique par défaut.
  final MivaQrType type;

  /// Taille globale du QR code (largeur = hauteur).
  final double size;

  /// Couleur personnalisée optionnelle (ex: synchronisée sur la couleur de la carte du commerce).
  final Color? customColor;

  /// Afficher ou non le logo MivaFid au centre.
  final bool showLogo;

  /// Chemin de l'image de logo au centre.
  final String logoAsset;

  /// Marge interne entre la plaque blanche et les motifs du QR code.
  final EdgeInsetsGeometry padding;

  /// Arrondi de la plaque de support blanche.
  final BorderRadiusGeometry borderRadius;

  const MivaQrCode({
    super.key,
    required this.data,
    this.type = MivaQrType.clientCard,
    this.size = 200,
    this.customColor,
    this.showLogo = true,
    this.logoAsset = 'assets/images/logo_mivaFid_icon.png',
    this.padding = const EdgeInsets.all(12),
    this.borderRadius = const BorderRadius.all(Radius.circular(22)),
  });

  /// Résolution de la couleur thématique signature selon le type d'usage.
  Color get _effectiveColor {
    if (customColor != null) {
      // Sécurité optique : si une couleur personnalisée est trop claire, on
      // l'assombrit pour que les modules conservent un contraste net sur fond blanc.
      if (customColor!.computeLuminance() > 0.65) {
        return HSLColor.fromColor(customColor!).withLightness(0.35).toColor();
      }
      return customColor!;
    }
    switch (type) {
      case MivaQrType.merchant:
        return const Color(0xFF7C3AED); // Violet électrique MivaFid Merchant
      case MivaQrType.reward:
        return const Color(0xFFD97706); // Or ambré vibrant (haute visibilité & contraste)
      case MivaQrType.clientCard:
        return const Color(0xFF4F46E5); // Indigo royal MivaFid
      case MivaQrType.referral:
        return const Color(0xFF059669); // Vert émeraude de parrainage
      case MivaQrType.download:
        return const Color(0xFF0284C7); // Bleu océan
    }
  }

  @override
  Widget build(BuildContext context) {
    if (data.trim().isEmpty) {
      return SizedBox(
        width: size,
        height: size,
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    final qrColor = _effectiveColor;
    // Ratio du badge logo : ~23% de la surface totale pour rester bien en-dessous
    // de la limite des 30% du niveau de redondance H.
    final badgeSize = (size * 0.23).clamp(32.0, 60.0);
    final logoSize = badgeSize * 0.72;
    final badgeRadius = badgeSize * 0.32;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: qrColor.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: padding,
              child: QrImageView(
                data: data,
                size: size,
                backgroundColor: Colors.white,
                // Correction d'erreur maximale (High: 30%) garantissant un scan instantané
                errorCorrectionLevel: QrErrorCorrectLevel.H,
                padding: EdgeInsets.zero,
                eyeStyle: QrEyeStyle(
                  eyeShape: QrEyeShape.circle,
                  color: qrColor,
                ),
                dataModuleStyle: QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.circle,
                  color: qrColor,
                ),
              ),
            ),

            // Pastille centrale avec le logo MivaFid et zone de protection blanche
            if (showLogo)
              Container(
                width: badgeSize,
                height: badgeSize,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(badgeRadius),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  border: Border.all(
                    color: qrColor.withValues(alpha: 0.15),
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(badgeRadius * 0.8),
                  child: Image.asset(
                    logoAsset,
                    width: logoSize,
                    height: logoSize,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
