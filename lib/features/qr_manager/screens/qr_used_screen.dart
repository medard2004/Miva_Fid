import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/services/app_notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/miva_qr_code.dart';
import '../models/managed_qr_code.dart';
import '../providers/qr_manager_providers.dart';
import 'qr_activation_screen.dart';

/// Page 3 : Voir la liste des QR codes utilisés et les liens configurés derrière chacun.
class QrUsedScreen extends ConsumerStatefulWidget {
  const QrUsedScreen({super.key});

  @override
  ConsumerState<QrUsedScreen> createState() => _QrUsedScreenState();
}

class _QrUsedScreenState extends ConsumerState<QrUsedScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openLink(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        AppNotificationService.showError(
          'Impossible d\'ouvrir le lien : $url',
          context: context,
        );
      }
    }
  }

  void _openEdit(ManagedQrCode qr) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.92,
        child: QrActivationScreen(
          qrCodeOrId: qr.code,
          initialQr: qr,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final qrCodesAsync = ref.watch(qrCodesProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: RefreshIndicator(
              onRefresh: () => ref.read(qrCodesProvider.notifier).loadAll(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
              qrCodesAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (err, _) => Text('Erreur: $err'),
                data: (allList) {
                  // Filtre uniquement les QR codes assignés / utilisés
                  final usedList = allList
                      .where((qr) => qr.status == QrCodeStatus.assigned)
                      .toList();

                  final filtered = usedList.where((qr) {
                    if (_searchQuery.isEmpty) return true;
                    final matchCode = qr.code.toLowerCase().contains(_searchQuery);
                    final matchUrl = qr.targetUrl?.toLowerCase().contains(_searchQuery) ?? false;
                    final matchMerchant = qr.merchantName?.toLowerCase().contains(_searchQuery) ?? false;
                    final matchLocation = qr.locationLabel?.toLowerCase().contains(_searchQuery) ?? false;
                    return matchCode || matchUrl || matchMerchant || matchLocation;
                  }).toList();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // En-tête : Titre & Compteur
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Text(
                                'QR Codes Utilisés',
                                style: AppTextStyles.labelBold().copyWith(fontSize: 16),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF16A34A).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${usedList.length} actifs',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF16A34A),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '${usedList.fold<int>(0, (sum, item) => sum + item.scanCount)} scans au total',
                            style: AppTextStyles.caption().copyWith(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Sp.sm),

                      // Champ de recherche
                      TextField(
                        controller: _searchController,
                        onChanged: (val) =>
                            setState(() => _searchQuery = val.trim().toLowerCase()),
                        decoration: InputDecoration(
                          hintText: 'Rechercher par code, lien ou commerce...',
                          prefixIcon: const Icon(LucideIcons.search, size: 18),
                          filled: true,
                          fillColor: AppColors.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: AppColors.border),
                          ),
                        ),
                      ),
                      const SizedBox(height: Sp.md),

                      if (filtered.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(Sp.xl),
                          alignment: Alignment.center,
                          child: Column(
                            children: [
                              Icon(LucideIcons.link2Off,
                                  size: 48,
                                  color: AppColors.textSecondary.withValues(alpha: 0.4)),
                              const SizedBox(height: Sp.sm),
                              Text(
                                usedList.isEmpty
                                    ? 'Aucun QR code utilisé pour le moment'
                                    : 'Aucun QR code correspondant',
                                style: AppTextStyles.labelBold(),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                usedList.isEmpty
                                    ? 'Scannez un QR code vide depuis l\'onglet Scan pour lui associer son premier lien.'
                                    : 'Modifiez vos critères de recherche.',
                                textAlign: TextAlign.center,
                                style: AppTextStyles.caption().copyWith(
                                    color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        )
                      else
                        ...filtered.map((qr) => _buildUsedCard(qr)),
                    ],
                  );
                },
              ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUsedCard(ManagedQrCode qr) {
    final redirectUrl = qr.buildRedirectUrl();
    final targetUrl = qr.targetUrl ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: Sp.sm),
      padding: const EdgeInsets.all(Sp.sm + 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Ligne 1 : Code court + Badge Statut + Nom Commerce
          Row(
            children: [
              MivaQrCode(
                data: redirectUrl,
                size: 52,
                showLogo: true,
                padding: const EdgeInsets.all(3),
                borderRadius: BorderRadius.circular(8),
              ),
              const SizedBox(width: 12),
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
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF16A34A).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Actif',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF16A34A),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      qr.merchantName?.isNotEmpty == true
                          ? qr.merchantName!
                          : 'Établissement non précisé',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.body().copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (qr.locationLabel?.isNotEmpty == true) ...[
                      const SizedBox(height: 1),
                      Text(
                        qr.locationLabel!,
                        style: AppTextStyles.caption().copyWith(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // Bouton Modifier
              IconButton(
                icon: const Icon(LucideIcons.penLine, size: 18),
                tooltip: 'Modifier le lien',
                onPressed: () => _openEdit(qr),
              ),
            ],
          ),
          const SizedBox(height: Sp.sm),

          // Ligne 2 : LE LIEN EXACT DERRIÈRE LE QR CODE (mis en avant)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF7C3AED).withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                const Icon(LucideIcons.link2, size: 16, color: Color(0xFF7C3AED)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    targetUrl,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF7C3AED),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: () => _openLink(targetUrl),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF7C3AED),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.externalLink, size: 12, color: Colors.white),
                        SizedBox(width: 4),
                        Text(
                          'Tester',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Ligne 3 : Stats de scans & Date d'activation
          const SizedBox(height: 6),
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
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              if (qr.configuredAt != null)
                Text(
                  'Activé le ${qr.configuredAt!.day.toString().padLeft(2, '0')}/${qr.configuredAt!.month.toString().padLeft(2, '0')}/${qr.configuredAt!.year}',
                  style: AppTextStyles.caption().copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 10.5,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
