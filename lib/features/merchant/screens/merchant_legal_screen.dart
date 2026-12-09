import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:miva_fid/core/config/legal_constants.dart';
import 'package:miva_fid/core/theme/app_colors.dart';
import 'package:miva_fid/core/theme/app_text_styles.dart';
import 'package:miva_fid/core/widgets/app_button.dart';
import 'package:miva_fid/l10n/gen/app_localizations.dart';

enum MerchantLegalDocument { terms, privacy }

class MerchantLegalScreen extends StatelessWidget {
  final MerchantLegalDocument document;

  const MerchantLegalScreen({super.key, required this.document});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final isTerms = document == MerchantLegalDocument.terms;
    final title = isTerms ? t.legalTermsTitle : t.legalPrivacyTitle;
    final url = isTerms ? LegalConstants.termsUrl : LegalConstants.privacyUrl;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(title, style: AppTextStyles.h3().copyWith(color: AppColors.textPrimary)),
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          icon: Icon(LucideIcons.arrowLeft, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Version ${LegalConstants.currentLegalVersion} — Dernière mise à jour : 9 décembre 2026',
              style: AppTextStyles.bodyMd().copyWith(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Le document officiel complet de MivaFid (édité par DigitalVision, Lomé, Togo) est consultable en ligne :',
              style: AppTextStyles.bodyMd().copyWith(color: AppColors.textPrimary),
            ),
            const SizedBox(height: 10),
            SelectableText(
              url,
              style: AppTextStyles.bodyMd().copyWith(
                color: AppColors.merchant,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 24),
            AppButton.merchant(
              isTerms
                  ? 'Consulter les CGU officielles'
                  : 'Consulter la politique de confidentialité',
              onPressed: isTerms
                  ? LegalConstants.openTermsOfUse
                  : LegalConstants.openPrivacyPolicy,
            ),
            const SizedBox(height: 16),
            Text(
              'Contact : digitalvisiontg@gmail.com',
              style: AppTextStyles.caption().copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
