import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/miva_qr_code.dart';
import '../models/managed_qr_code.dart';
import '../services/qr_pdf_batch_service.dart';

/// Carte affichant un QR code géré dans la liste avec statut, stats et actions.
class ManagedQrCard extends StatelessWidget {
  final ManagedQrCode qr;
  final VoidCallback onConfigure;
  final VoidCallback? onRevoke;
  final VoidCallback? onReactivate;
  final VoidCallback? onDelete;

  const ManagedQrCard({
    super.key,
    required this.qr,
    required this.onConfigure,
    this.onRevoke,
    this.onReactivate,
    this.onDelete,
  });

  Future<void> _testLink(BuildContext context) async {
    final url = qr.targetUrl;
    if (url == null || url.trim().isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Impossible d\'ouvrir l\'URL : $url'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _printSingle(BuildContext context) async {
    try {
      await QrPdfBatchService.printOrShare(
        qrCodes: [qr],
        layout: QrPrintLayout.standDisplayA5,
        batchTitle: 'QR_${qr.code}',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de l\'impression : $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor;
    final redirectUrl = qr.buildRedirectUrl();

    return Container(
      margin: const EdgeInsets.only(bottom: Sp.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: Rd.card,
        border: Border.all(
          color: AppColors.border.withValues(alpha: 0.5),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(Sp.sm + 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Ligne supérieure : Code court, Badge Statut et Menu
            Row(
              children: [
                // Mini-aperçu du QR avec design MivaQrCode officiel
                MivaQrCode(
                  data: redirectUrl,
                  size: 58,
                  showLogo: true,
                  padding: const EdgeInsets.all(3),
                  borderRadius: BorderRadius.circular(10),
                ),
                const SizedBox(width: Sp.sm + 4),

                // Informations du QR
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            qr.code,
                            style: AppTextStyles.labelBold().copyWith(
                              fontSize: 16,
                              letterSpacing: 1.1,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildStatusBadge(statusColor),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        qr.merchantName?.isNotEmpty == true
                            ? qr.merchantName!
                            : (qr.isConfigured ? 'Cible configurée' : 'Non assigné (Vierge)'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body().copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: qr.isConfigured
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                      if (qr.locationLabel?.isNotEmpty == true) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(LucideIcons.mapPin,
                                size: 12, color: AppColors.textSecondary),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                qr.locationLabel!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption().copyWith(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                // Menu d'options
                PopupMenuButton<String>(
                  icon: Icon(LucideIcons.ellipsisVertical,
                      size: 20, color: AppColors.textSecondary),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  onSelected: (value) {
                    switch (value) {
                      case 'configure':
                        onConfigure();
                        break;
                      case 'test':
                        _testLink(context);
                        break;
                      case 'print':
                        _printSingle(context);
                        break;
                      case 'revoke':
                        onRevoke?.call();
                        break;
                      case 'reactivate':
                        onReactivate?.call();
                        break;
                      case 'delete':
                        onDelete?.call();
                        break;
                    }
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem(
                      value: 'configure',
                      child: Row(
                        children: [
                          Icon(LucideIcons.penLine,
                              size: 16, color: AppColors.textPrimary),
                          const SizedBox(width: 8),
                          Text(qr.isConfigured ? 'Modifier la cible' : 'Configurer'),
                        ],
                      ),
                    ),
                    if (qr.isConfigured)
                      const PopupMenuItem(
                        value: 'test',
                        child: Row(
                          children: [
                            Icon(LucideIcons.externalLink,
                                size: 16, color: Color(0xFF2563EB)),
                            SizedBox(width: 8),
                            Text('Tester le lien'),
                          ],
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'print',
                      child: Row(
                        children: [
                          Icon(LucideIcons.printer,
                              size: 16, color: Color(0xFF7C3AED)),
                          SizedBox(width: 8),
                          Text('Imprimer présentoir'),
                        ],
                      ),
                    ),
                    if (qr.status == QrCodeStatus.assigned)
                      const PopupMenuItem(
                        value: 'revoke',
                        child: Row(
                          children: [
                            Icon(LucideIcons.ban,
                                size: 16, color: Color(0xFFDC2626)),
                            SizedBox(width: 8),
                            Text('Désactiver / Révoquer'),
                          ],
                        ),
                      )
                    else if (qr.status == QrCodeStatus.revoked)
                      const PopupMenuItem(
                        value: 'reactivate',
                        child: Row(
                          children: [
                            Icon(LucideIcons.refreshCw,
                                size: 16, color: Color(0xFF16A34A)),
                            SizedBox(width: 8),
                            Text('Réactiver'),
                          ],
                        ),
                      ),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(LucideIcons.trash2,
                              size: 16, color: Color(0xFFDC2626)),
                          SizedBox(width: 8),
                          Text('Supprimer',
                              style: TextStyle(color: Color(0xFFDC2626))),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),

            // URL Cible ou Message non assigné
            const SizedBox(height: Sp.sm),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: qr.isConfigured
                    ? AppColors.primary.withValues(alpha: 0.05)
                    : AppColors.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.border.withValues(alpha: 0.3),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _destinationIcon,
                    size: 14,
                    color: qr.isConfigured
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      qr.targetUrl ?? 'Aucune URL assignée — Prêt pour le terrain',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption().copyWith(
                        fontSize: 12,
                        color: qr.isConfigured
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                        fontWeight: qr.isConfigured
                            ? FontWeight.w500
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                  if (qr.isConfigured) ...[
                    const SizedBox(width: 4),
                    InkWell(
                      onTap: () => _testLink(context),
                      borderRadius: BorderRadius.circular(4),
                      child: const Padding(
                        padding: EdgeInsets.all(2.0),
                        child: Icon(LucideIcons.externalLink,
                            size: 14, color: AppColors.primary),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Ligne basse : Compteur de scans, Lot et bouton d'action rapide
            const SizedBox(height: Sp.xs + 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.scanLine,
                        size: 13, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      '${qr.scanCount} scan${qr.scanCount > 1 ? "s" : ""}',
                      style: AppTextStyles.caption().copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Lot : ${qr.batchId}',
                      style: AppTextStyles.caption().copyWith(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: onConfigure,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  ),
                  child: Text(
                    qr.isConfigured ? 'Modifier' : 'Configurer',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 0.8),
      ),
      child: Text(
        qr.status.label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Color get _statusColor {
    switch (qr.status) {
      case QrCodeStatus.assigned:
        return const Color(0xFF16A34A);
      case QrCodeStatus.unassigned:
        return const Color(0xFFF59E0B);
      case QrCodeStatus.revoked:
        return const Color(0xFFDC2626);
    }
  }

  IconData get _destinationIcon {
    switch (qr.destinationType) {
      case QrDestinationType.mivaFidProgram:
        return LucideIcons.badgePercent;
      case QrDestinationType.googleReview:
        return LucideIcons.star;
      case QrDestinationType.socialMedia:
        return LucideIcons.share2;
      case QrDestinationType.customUrl:
        return LucideIcons.link;
    }
  }
}
