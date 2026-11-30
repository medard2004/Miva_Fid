import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/managed_qr_code.dart';
import '../providers/qr_manager_providers.dart';
import '../services/qr_pdf_batch_service.dart';
import '../widgets/managed_qr_card.dart';
import 'qr_activation_screen.dart';
import 'qr_batch_creation_sheet.dart';

/// Tableau de bord central de gestion des QR codes physiques pour l'équipe MivaFid.
class QrManagerDashboardScreen extends ConsumerStatefulWidget {
  const QrManagerDashboardScreen({super.key});

  @override
  ConsumerState<QrManagerDashboardScreen> createState() =>
      _QrManagerDashboardScreenState();
}

class _QrManagerDashboardScreenState
    extends ConsumerState<QrManagerDashboardScreen> {
  final TextEditingController _searchController = TextEditingController();
  QrCodeStatus? _selectedStatusFilter;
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

  void _openActivation({ManagedQrCode? qr, String? code}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.92,
        child: QrActivationScreen(
          qrCodeOrId: code ?? qr?.code ?? '',
          initialQr: qr,
        ),
      ),
    );
  }

  /// Ouvre le scanner intégré pour scanner directement un sticker physique
  void _openScanner() {
    context.push('/client/scan');
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(qrStatsProvider);
    final qrCodesAsync = ref.watch(qrCodesProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Gestionnaire de QR Codes',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        leading: IconButton(
          icon: Icon(LucideIcons.chevronLeft, color: AppColors.textPrimary),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.of(context).pop();
            } else {
              context.go('/merchant');
            }
          },
        ),
        actions: [
          IconButton(
            tooltip: 'Scanner un QR physique',
            icon: const Icon(LucideIcons.scanLine, color: Color(0xFF7C3AED)),
            onPressed: _openScanner,
          ),
          IconButton(
            tooltip: 'Imprimer un nouveau lot',
            icon: const Icon(LucideIcons.printer, color: Color(0xFF7C3AED)),
            onPressed: _openBatchCreation,
          ),
          IconButton(
            tooltip: 'Actualiser',
            icon: Icon(LucideIcons.refreshCw, color: AppColors.textPrimary, size: 20),
            onPressed: () => ref.read(qrCodesProvider.notifier).loadAll(),
          ),
        ],
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.read(qrCodesProvider.notifier).loadAll(),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: Sp.md, vertical: Sp.sm),
            children: [
              // 1. Statistiques rapides
              _buildStatsRow(stats),
              const SizedBox(height: Sp.md),

              // 2. Boutons d'actions rapides (Scanner un QR physique / Imprimer un lot)
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _openBatchCreation,
                      icon: const Icon(LucideIcons.plus, size: 18),
                      label: const Text('Imprimer un lot'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7C3AED),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: Sp.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openActivation(code: ''),
                      icon: const Icon(LucideIcons.qrCode, size: 18),
                      label: const Text('Associer un code'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Sp.md),

              // 3. Barre de recherche
              TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'Rechercher par code (ex: MVF-...), commerce, lieu...',
                  prefixIcon: const Icon(LucideIcons.search, size: 18),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(LucideIcons.x, size: 16),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                ),
              ),
              const SizedBox(height: Sp.sm),

              // 4. Filtres par statut
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterChip('Tous (${stats.totalCount})', null),
                    _buildFilterChip('Vierges (${stats.unassignedCount})', QrCodeStatus.unassigned),
                    _buildFilterChip('Actifs (${stats.assignedCount})', QrCodeStatus.assigned),
                    _buildFilterChip('Révoqués (${stats.revokedCount})', QrCodeStatus.revoked),
                  ],
                ),
              ),
              const SizedBox(height: Sp.md),

              // 5. Liste des QR Codes
              qrCodesAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(Sp.xl),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (err, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(Sp.lg),
                    child: Text('Erreur de chargement: $err'),
                  ),
                ),
                data: (list) {
                  final filtered = list.where((qr) {
                    if (_selectedStatusFilter != null && qr.status != _selectedStatusFilter) {
                      return false;
                    }
                    if (_searchQuery.isNotEmpty) {
                      final matchCode = qr.code.toLowerCase().contains(_searchQuery);
                      final matchName = qr.merchantName?.toLowerCase().contains(_searchQuery) ?? false;
                      final matchLocation = qr.locationLabel?.toLowerCase().contains(_searchQuery) ?? false;
                      final matchUrl = qr.targetUrl?.toLowerCase().contains(_searchQuery) ?? false;
                      final matchBatch = qr.batchId.toLowerCase().contains(_searchQuery);
                      return matchCode || matchName || matchLocation || matchUrl || matchBatch;
                    }
                    return true;
                  }).toList();

                  if (filtered.isEmpty) {
                    return _buildEmptyState();
                  }

                  return Column(
                    children: [
                      // En-tête de section avec impression de la sélection
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${filtered.length} QR code${filtered.length > 1 ? "s" : ""}',
                            style: AppTextStyles.caption().copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          if (filtered.isNotEmpty)
                            TextButton.icon(
                              onPressed: () {
                                QrPdfBatchService.printOrShare(
                                  qrCodes: filtered,
                                  layout: QrPrintLayout.stickersGrid12,
                                  batchTitle: 'Export_Selection',
                                );
                              },
                              icon: const Icon(LucideIcons.printer, size: 14),
                              label: const Text('Imprimer la sélection', style: TextStyle(fontSize: 12)),
                            ),
                        ],
                      ),
                      const SizedBox(height: Sp.xs),

                      ...filtered.map((qr) {
                        return ManagedQrCard(
                          qr: qr,
                          onConfigure: () => _openActivation(qr: qr),
                          onRevoke: () => ref.read(qrCodesProvider.notifier).revoke(qr.id),
                          onReactivate: () => ref.read(qrCodesProvider.notifier).reactivate(qr.id),
                          onDelete: () => ref.read(qrCodesProvider.notifier).delete(qr.id),
                        );
                      }),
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

  Widget _buildFilterChip(String label, QrCodeStatus? status) {
    final isSelected = _selectedStatusFilter == status;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        selectedColor: const Color(0xFF7C3AED).withValues(alpha: 0.15),
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? const Color(0xFF7C3AED) : AppColors.textSecondary,
        ),
        backgroundColor: AppColors.surface,
        onSelected: (selected) {
          setState(() {
            _selectedStatusFilter = selected ? status : null;
          });
        },
      ),
    );
  }

  Widget _buildStatsRow(QrManagerStats stats) {
    return Row(
      children: [
        _buildStatTile(
          value: stats.totalCount.toString(),
          label: 'Total générés',
          color: const Color(0xFF7C3AED),
          icon: LucideIcons.qrCode,
        ),
        const SizedBox(width: 8),
        _buildStatTile(
          value: stats.unassignedCount.toString(),
          label: 'En stock (Vierges)',
          color: const Color(0xFFF59E0B),
          icon: LucideIcons.box,
        ),
        const SizedBox(width: 8),
        _buildStatTile(
          value: stats.assignedCount.toString(),
          label: 'Actifs terrain',
          color: const Color(0xFF16A34A),
          icon: LucideIcons.checkCircle2,
        ),
        const SizedBox(width: 8),
        _buildStatTile(
          value: stats.totalScans.toString(),
          label: 'Total scans',
          color: const Color(0xFF2563EB),
          icon: LucideIcons.scanLine,
        ),
      ],
    );
  }

  Widget _buildStatTile({
    required String value,
    required String label,
    required Color color,
    required IconData icon,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(height: 4),
            Text(
              value,
              style: AppTextStyles.labelBold().copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption().copyWith(
                fontSize: 9.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(Sp.xl),
      alignment: Alignment.center,
      child: Column(
        children: [
          Icon(LucideIcons.packageOpen, size: 56, color: AppColors.textSecondary.withValues(alpha: 0.4)),
          const SizedBox(height: Sp.sm),
          Text(
            'Aucun QR Code trouvé',
            style: AppTextStyles.labelBold().copyWith(fontSize: 16),
          ),
          const SizedBox(height: 4),
          Text(
            'Imprimez un premier lot de stickers pré-imprimés pour démarrer l\'onboarding terrain.',
            textAlign: TextAlign.center,
            style: AppTextStyles.caption().copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: Sp.md),
          ElevatedButton.icon(
            onPressed: _openBatchCreation,
            icon: const Icon(LucideIcons.printer, size: 18),
            label: const Text('Générer un premier lot de stickers'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C3AED),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
