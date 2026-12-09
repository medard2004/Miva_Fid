import 'package:flutter/material.dart';
import 'package:miva_fid/core/config/legal_constants.dart';
import 'package:miva_fid/features/client/core/theme/app_colors.dart';
import 'package:miva_fid/features/client/core/theme/app_text_styles.dart';
import 'package:miva_fid/features/client/widgets/components/components.dart';
import 'package:miva_fid/features/client/widgets/shared/app_detail_bar.dart';
import 'package:miva_fid/l10n/gen/app_localizations.dart';

/// Document légal affiché par [LegalScreen] (redirige vers la source officielle).
enum LegalDocument { terms, privacy }

class LegalScreen extends StatelessWidget {
  final LegalDocument document;

  const LegalScreen({super.key, required this.document});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final isTerms = document == LegalDocument.terms;
    final title = isTerms ? t.legalTermsTitle : t.legalPrivacyTitle;
    final url = isTerms ? LegalConstants.termsUrl : LegalConstants.privacyUrl;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppDetailBar(title: title),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Version ${LegalConstants.currentLegalVersion} — Dernière mise à jour : 9 décembre 2026',
              style: AppTextStyles.bodySmall(
                color: AppColors.inkMuted(opacity: 0.65),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Le document officiel complet de MivaFid (édité par DigitalVision, Lomé, Togo) est consultable en ligne :',
              style: AppTextStyles.bodyMedium(),
            ),
            const SizedBox(height: 10),
            SelectableText(
              url,
              style: AppTextStyles.bodySmall(color: AppColors.primary),
            ),
            const SizedBox(height: 24),
            AppButton(
              label: isTerms
                  ? 'Consulter les CGU officielles'
                  : 'Consulter la politique de confidentialité',
              fullWidth: true,
              onTap: isTerms
                  ? LegalConstants.openTermsOfUse
                  : LegalConstants.openPrivacyPolicy,
            ),
            const SizedBox(height: 16),
            Text(
              'Contact : digitalvisiontg@gmail.com',
              style: AppTextStyles.bodySmall(
                color: AppColors.inkMuted(opacity: 0.65),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
