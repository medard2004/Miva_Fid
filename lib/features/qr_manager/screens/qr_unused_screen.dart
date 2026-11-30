import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/miva_qr_code.dart';
import '../models/managed_qr_code.dart';
import '../providers/qr_manager_providers.dart';
import '../services/qr_pdf_batch_service.dart';
import 'qr_activation_screen.dart';
import 'qr_batch_creation_sheet.dart';

/// Page 2 : Générer de nouveaux QR codes vides et voir la liste des QR codes vides disponibles.
class QrUnusedScreen extends ConsumerStatefulWidget {
  const QrUnusedScreen({super.key});

  @override
  ConsumerState<QrUnusedScreen> createState() => _QrUnusedScreenState();
}

class _QrUnusedScreenState extends ConsumerState<QrUnusedScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openBatchCreation() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const QrBatchCreationSheet(),
    );
  }

  void _openAssign(ManagedQrCode qr) {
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
        child: RefreshIndicator(
          onRefresh: () => ref.read(qrCodesProvider.notifier).loadAll(),
          child: ListView(
            padding: const EdgeInsets.all(Sp.md),
            children: [
              // 1. Carte d'action : Générer de nouveaux QR codes vides
              Container(
                padding: const EdgeInsets.all(Sp.md),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF7C3AED), Color(0xFF6D28D9)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(LucideIcons.printer,
                              color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Générer & Imprimer des QR Vides',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Créez une nouvelle série de stickers vierges au design officiel MivaFid prêts à emporter sur le terrain.',
                      style: TextStyle(color: Colors.white70, fontSize: 12.5),
                    ),
                    const SizedBox(height: Sp.md),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _openBatchCreation,
                        icon: const Icon(LucideIcons.plus, size: 18),
                        label: const Text('Créer un lot de QR codes vides'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF7C3AED),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Sp.lg),

              // 2. Titre de section & Recherche
              qrCodesAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (err, _) => Text('Erreur: $err'),
                data: (allList) {
                  // Filtre uniquement les QR codes non assignés / vides
                  final unassignedList = allList
                      .where((qr) => qr.status == QrCodeStatus.unassigned)
                      .toList();

                  final filtered = unassignedList.where((qr) {
                    if (_searchQuery.isEmpty) return true;
                    return qr.code.toLowerCase().contains(_searchQuery) ||
                        qr.batchId.toLowerCase().contains(_searchQuery);
                  }).toList();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Text(
                                'QR Codes Vides Disponibles',
                                style: AppTextStyles.labelBold().copyWith(fontSize: 15),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${unassignedList.length} en stock',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFD97706),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (filtered.isNotEmpty)
                            TextButton.icon(
                              onPressed: () {
                                QrPdfBatchService.printOrShare(
                                  qrCodes: filtered,
                                  layout: QrPrintLayout.stickersGrid12,
                                  batchTitle: 'Planche_Vides',
                                );
                              },
                              icon: const Icon(LucideIcons.printer, size: 14),
                              label: const Text('Tout imprimer',
                                  style: TextStyle(fontSize: 12)),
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
                          hintText: 'Filtrer par code (ex: MVF-...) ou lot...',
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
                              Icon(LucideIcons.box,
                                  size: 48,
                                  color: AppColors.textSecondary.withValues(alpha: 0.4)),
                              const SizedBox(height: Sp.sm),
                              Text(
                                unassignedList.isEmpty
                                    ? 'Aucun QR code vide en stock'
                                    : 'Aucun résultat trouvé pour votre recherche',
                                style: AppTextStyles.labelBold(),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                unassignedList.isEmpty
                                    ? 'Générez un nouveau lot pour obtenir des QR codes prêts à être imprimés et assignés.'
                                    : 'Essayez avec un autre code ou lot.',
                                textAlign: TextAlign.center,
                                style: AppTextStyles.caption().copyWith(
                                    color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        )
                      else
                        ...filtered.map((qr) => _buildUnusedCard(qr)),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUnusedCard(ManagedQrCode qr) {
    final redirectUrl = qr.buildRedirectUrl();

    return Container(
      margin: const EdgeInsets.only(bottom: Sp.sm),
      padding: const EdgeInsets.all(Sp.sm + 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          // QR officiel miniature
          MivaQrCode(
            data: redirectUrl,
            size: 54,
            showLogo: true,
            padding: const EdgeInsets.all(3),
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(width: 12),

          // Code et lot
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
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Vierge',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFD97706),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Lot : ${qr.batchId}',
                  style: AppTextStyles.caption().copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),

          // Bouton d'action "Mettre un lien"
          ElevatedButton.icon(
            onPressed: () => _openAssign(qr),
            icon: const Icon(LucideIcons.link, size: 14),
            label: const Text('Mettre un lien'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C3AED),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
