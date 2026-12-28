import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../utils/commerce_icons.dart';

/// Sélecteur moderne à choix unique parmi les 9 secteurs d'activité Miva Fid.
/// Affiche un champ épuré qui ouvre une feuille de sélection sans sous-catégorie.
class BusinessSectorPickerField extends StatelessWidget {
  const BusinessSectorPickerField({
    super.key,
    required this.value,
    required this.onChanged,
    this.validator,
    this.hintText = 'Sélectionnez un secteur d\'activité',
    this.fillColor,
  });

  final String? value;
  final ValueChanged<String> onChanged;
  final FormFieldValidator<String>? validator;
  final String hintText;
  final Color? fillColor;

  @override
  Widget build(BuildContext context) {
    final current = (value != null && value!.trim().isNotEmpty)
        ? value!.trim()
        : null;

    return FormField<String>(
      initialValue: current,
      validator: (_) => validator?.call(current),
      builder: (field) {
        final hasError = field.hasError;
        final borderColor = hasError ? AppColors.danger : AppColors.border;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Material(
              color: fillColor ?? AppColors.surface,
              borderRadius: Rd.input,
              child: InkWell(
                borderRadius: Rd.input,
                onTap: () async {
                  FocusScope.of(context).unfocus();
                  final picked = await _showSectorSheet(context, current);
                  if (picked != null) {
                    field.didChange(picked);
                    onChanged(picked);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Sp.md,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: Rd.input,
                    border: Border.all(color: borderColor, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: current != null
                              ? AppColors.merchant.withValues(alpha: 0.12)
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          current != null
                              ? iconForCommerceType(current)
                              : LucideIcons.briefcase,
                          size: 17,
                          color: current != null
                              ? AppColors.merchant
                              : AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          current ?? hintText,
                          style: AppTextStyles.bodyMd().copyWith(
                            color: current != null
                                ? AppColors.textPrimary
                                : AppColors.textSecondary.withValues(alpha: 0.65),
                            fontWeight: current != null
                                ? FontWeight.w500
                                : FontWeight.w400,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        LucideIcons.chevronDown,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (hasError && field.errorText != null) ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(
                  field.errorText!,
                  style: AppTextStyles.caption().copyWith(
                    color: AppColors.danger,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Future<String?> _showSectorSheet(BuildContext context, String? selected) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      constraints: const BoxConstraints(maxWidth: 540),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final maxHeight = MediaQuery.of(ctx).size.height * 0.78;
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(Sp.lg, Sp.md, Sp.md, Sp.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Secteur d\'activité',
                              style: AppTextStyles.h3().copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Choisissez le secteur principal de votre établissement',
                              style: AppTextStyles.caption().copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: Icon(
                          LucideIcons.x,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(Sp.md),
                    itemCount: kBusinessSectors.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final sector = kBusinessSectors[index];
                      final isSelected = selected == sector;
                      return Material(
                        color: isSelected
                            ? AppColors.merchant.withValues(alpha: 0.08)
                            : AppColors.background.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => Navigator.of(ctx).pop(sector),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.merchant
                                    : AppColors.border,
                                width: isSelected ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.merchant
                                        : AppColors.surface,
                                    borderRadius: BorderRadius.circular(10),
                                    border: isSelected
                                        ? null
                                        : Border.all(color: AppColors.border),
                                  ),
                                  child: Icon(
                                    iconForCommerceType(sector),
                                    size: 18,
                                    color: isSelected
                                        ? Colors.white
                                        : AppColors.merchant,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    sector,
                                    style: AppTextStyles.bodyMd().copyWith(
                                      color: AppColors.textPrimary,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (isSelected)
                                  const Icon(
                                    LucideIcons.check,
                                    size: 18,
                                    color: AppColors.merchant,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
