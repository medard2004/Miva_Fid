import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/services/app_notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../providers/qr_manager_providers.dart';
import '../services/qr_pdf_batch_service.dart';
import '../widgets/qr_export_sheet.dart';

/// Modal pour configurer et générer une nouvelle série de QR codes physiques avec export PDF.
class QrBatchCreationSheet extends ConsumerStatefulWidget {
  const QrBatchCreationSheet({super.key});

  @override
  ConsumerState<QrBatchCreationSheet> createState() =>
      _QrBatchCreationSheetState();
}

class _QrBatchCreationSheetState extends ConsumerState<QrBatchCreationSheet> {
  int _selectedCount = 5;
  late TextEditingController _quantityController;
  late TextEditingController _batchIdController;
  late TextEditingController _notesController;
  QrPrintLayout _selectedLayout = QrPrintLayout.standDisplayA5;
  bool _isGenerating = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final defaultBatch =
        'LOT-${now.year}${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    _quantityController = TextEditingController(text: '$_selectedCount');
    _batchIdController = TextEditingController(text: defaultBatch);
    _notesController = TextEditingController(text: 'Affiches A5 MivaFid');
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _batchIdController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _setQuantity(int qty) {
    final clamped = qty.clamp(1, 100);
    setState(() {
      _selectedCount = clamped;
      if (_quantityController.text != '$clamped') {
        _quantityController.text = '$clamped';
      }
    });
  }

  Future<void> _generateAndPrint() async {
    final batchId = _batchIdController.text.trim();
    final parsedQty = int.tryParse(_quantityController.text.trim()) ?? _selectedCount;
    final count = parsedQty.clamp(1, 100);
    if (batchId.isEmpty) return;

    setState(() {
      _selectedCount = count;
      _isGenerating = true;
    });

    final rootNavigator = Navigator.of(context, rootNavigator: true);

    try {
      final notifier = ref.read(qrCodesProvider.notifier);
      final newCodes = await notifier.generateBatch(
        count: count,
        batchId: batchId,
        defaultNotes: _notesController.text.trim().isNotEmpty
            ? _notesController.text.trim()
            : null,
      );

      if (mounted) {
        Navigator.of(context).pop();
        await QrExportSheet.show(
          rootNavigator.context,
          qrCodes: newCodes,
          layout: _selectedLayout,
          fileBaseName: batchId,
        );
      }
    } catch (e) {
      if (mounted) {
        AppNotificationService.showError(
          'Erreur lors de la génération : $e',
          context: context,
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
                        'Générez vos affiches A5 HD prêtes à imprimer',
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

            // Sélection libre de la quantité (1, 2, 5, 10... ou saisie directe)
            Text(
              'Quantité de QR Codes à générer :',
              style: AppTextStyles.caption().copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [1, 2, 5, 10, 24].map((qty) {
                final isSelected = _selectedCount == qty;
                return ChoiceChip(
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
                    if (selected) _setQuantity(qty);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _quantityController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: 'Ou saisissez la quantité exacte (1 à 100)',
                prefixIcon: const Icon(LucideIcons.layers, size: 18),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (val) {
                final parsed = int.tryParse(val.trim());
                if (parsed != null && parsed >= 1 && parsed <= 100) {
                  setState(() => _selectedCount = parsed);
                }
              },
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
