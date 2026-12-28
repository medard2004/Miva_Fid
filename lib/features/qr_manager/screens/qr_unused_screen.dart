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
import '../widgets/qr_export_sheet.dart';
import 'qr_activation_screen.dart';
import 'qr_batch_creation_sheet.dart';

/// Page 2 : Créer un lot et attribuer un lien aux QR codes vides (grille 2 colonnes).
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
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: RefreshIndicator(
              onRefresh: () => ref.read(qrCodesProvider.notifier).loadAll(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  qrCodesAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (err, _) => Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('Erreur: $err'),
                    ),
                    data: (allList) {
                      final unassignedList = allList
                          .where((qr) => qr.status == QrCodeStatus.unassigned)
                          .toList();

                      final filtered = unassignedList.where((qr) {
                        if (_searchQuery.isEmpty) return true;
                        return qr.code.toLowerCase().contains(_searchQuery) ||
                            qr.batchId.toLowerCase().contains(_searchQuery);
                      }).toList();

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Barre d'actions légère (stock + Nouveau lot + Imprimer)
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF7C3AED)
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  '${unassignedList.length} disponible${unassignedList.length > 1 ? 's' : ''}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF7C3AED),
                                  ),
                                ),
                              ),
                              const Spacer(),
                              if (filtered.isNotEmpty)
                                IconButton(
                                  tooltip: 'Exporter en A5 (PDF / Image)',
                                  onPressed: () {
                                    QrExportSheet.show(
                                      context,
                                      qrCodes: filtered,
                                      layout: QrPrintLayout.standDisplayA5,
                                      fileBaseName: 'Affiches_A5_MivaFid',
                                    );
                                  },
                                  icon: Icon(
                                    LucideIcons.printer,
                                    size: 19,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              const SizedBox(width: 4),
                              FilledButton.icon(
                                onPressed: _openBatchCreation,
                                icon: const Icon(LucideIcons.plus, size: 16),
                                label: const Text('Nouveau lot'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF7C3AED),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Champ de recherche compact
                          TextField(
                            controller: _searchController,
                            onChanged: (val) => setState(
                              () => _searchQuery = val.trim().toLowerCase(),
                            ),
                            decoration: InputDecoration(
                              hintText: 'Rechercher un code ou un lot…',
                              prefixIcon: const Icon(LucideIcons.search, size: 18),
                              isDense: true,
                              filled: true,
                              fillColor: AppColors.surface,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: AppColors.border),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: AppColors.border.withValues(alpha: 0.7),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          if (filtered.isEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Sp.lg,
                                vertical: Sp.xl,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: AppColors.border.withValues(alpha: 0.6),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Icon(
                                    LucideIcons.qrCode,
                                    size: 40,
                                    color: AppColors.textSecondary
                                        .withValues(alpha: 0.4),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    unassignedList.isEmpty
                                        ? 'Aucun QR code vide'
                                        : 'Aucun résultat',
                                    style: AppTextStyles.labelBold(),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    unassignedList.isEmpty
                                        ? 'Appuyez sur « Nouveau lot » pour générer vos affiches A5.'
                                        : 'Essayez avec un autre code ou lot.',
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.caption().copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final cols = constraints.maxWidth >= 680
                                    ? 3
                                    : 2;
                                return GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: filtered.length,
                                  gridDelegate:
                                      SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: cols,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                    childAspectRatio: 0.80,
                                  ),
                                  itemBuilder: (_, index) =>
                                      _buildUnusedGridCard(filtered[index]),
                                );
                              },
                            ),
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

  Widget _buildUnusedGridCard(ManagedQrCode qr) {
    final redirectUrl = qr.buildRedirectUrl();

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => _openAssign(qr),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: AppColors.border.withValues(alpha: 0.65),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // En-tête minimal : badge Vierge + bouton retélécharger A5
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'Vierge',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF7C3AED),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => QrExportSheet.show(
                      context,
                      qrCodes: [qr],
                      layout: QrPrintLayout.standDisplayA5,
                      fileBaseName: 'MivaFid_${qr.code}',
                    ),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        LucideIcons.download,
                        size: 15,
                        color: const Color(0xFF7C3AED),
                      ),
                    ),
                  ),
                ],
              ),

              // QR Code centré
              Expanded(
                child: Center(
                  child: MivaQrCode(
                    data: redirectUrl,
                    size: 96,
                    showLogo: true,
                    padding: const EdgeInsets.all(4),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),

              const SizedBox(height: 6),

              // ID du QR dans l'app + action discrète
              Text(
                qr.code,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelBold().copyWith(
                  fontSize: 13.5,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Attribuer un lien',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
