import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../providers/qr_manager_providers.dart';
import '../services/qr_pdf_batch_service.dart';

/// Modal pour configurer et générer une nouvelle série de QR codes physiques avec export PDF.
class QrBatchCreationSheet extends ConsumerStatefulWidget {
  const QrBatchCreationSheet({super.key});

  @override
  ConsumerState<QrBatchCreationSheet> createState() =>
      _QrBatchCreationSheetState();
}

class _QrBatchCreationSheetState extends ConsumerState<QrBatchCreationSheet> {
  int _selectedCount = 12;
  late TextEditingController _batchIdController;
  late TextEditingController _notesController;
  QrPrintLayout _selectedLayout = QrPrintLayout.stickersGrid12;
  bool _isGenerating = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final defaultBatch =
        'LOT-${now.year}${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    _batchIdController = TextEditingController(text: defaultBatch);
    _notesController = TextEditingController(text: 'Stickers comptoir MivaFid');
  }

  @override
  void dispose() {
    _batchIdController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _generateAndPrint() async {
    final batchId = _batchIdController.text.trim();
    if (batchId.isEmpty) return;

    setState(() => _isGenerating = true);

    try {
      final notifier = ref.read(qrCodesProvider.notifier);
      final newCodes = await notifier.generateBatch(
        count: _selectedCount,
        batchId: batchId,
        defaultNotes: _notesController.text.trim().isNotEmpty
            ? _notesController.text.trim()
            : null,
      );

      if (mounted) {
        Navigator.of(context).pop();

        // Ouvre directement l'impression / export PDF de la planche
        await QrPdfBatchService.printOrShare(
          qrCodes: newCodes,
          layout: _selectedLayout,
          batchTitle: batchId,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de la génération : $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + Sp.md,
        top: Sp.md,
        left: Sp.md,
        right: Sp.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Barre de préhension
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: Sp.md),

            // Titre & Sous-titre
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
                        'Imprimer un nouveau lot de QR Codes',
                        style: AppTextStyles.labelBold().copyWith(fontSize: 16),
                      ),
                      Text(
                        'Générez une planche de stickers prêts à être collés sur le terrain',
                        style: AppTextStyles.caption().copyWith(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: Sp.lg),

            // Sélection de la quantité
            Text(
              'Quantité de QR Codes à générer :',
              style: AppTextStyles.caption().copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [12, 24, 36, 48].map((qty) {
                final isSelected = _selectedCount == qty;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(
                        '$qty',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isSelected ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: const Color(0xFF7C3AED),
                      backgroundColor: AppColors.background,
                      onSelected: (selected) {
                        if (selected) setState(() => _selectedCount = qty);
                      },
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: Sp.md),

            // Identifiant du lot
            TextFormField(
              controller: _batchIdController,
              decoration: InputDecoration(
                labelText: 'Identifiant du lot d\'impression',
                hintText: 'Ex: LOT-LOME-2026-A',
                prefixIcon: const Icon(LucideIcons.hash, size: 18),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: Sp.sm),

            // Format d'impression
            Text(
              'Format et mise en page d\'impression :',
              style: AppTextStyles.caption().copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Column(
              children: QrPrintLayout.values.map((layout) {
                final isSelected = _selectedLayout == layout;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFF7C3AED).withValues(alpha: 0.08)
                        : AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF7C3AED)
                          : AppColors.border,
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: InkWell(
                    onTap: () => setState(() => _selectedLayout = layout),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Icon(
                            isSelected ? LucideIcons.checkCircle2 : LucideIcons.circle,
                            size: 18,
                            color: isSelected ? const Color(0xFF7C3AED) : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              layout.label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                color: isSelected ? const Color(0xFF7C3AED) : AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: Sp.md),

            // Bouton d'action
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isGenerating ? null : _generateAndPrint,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7C3AED),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _isGenerating
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          ),
                          SizedBox(width: 12),
                          Text('Génération des QR HD et du PDF...'),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(LucideIcons.printer, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Générer et Imprimer ($_selectedCount QR codes)',
                            style: const TextStyle(
                              fontSize: 15,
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
    );
  }
}
