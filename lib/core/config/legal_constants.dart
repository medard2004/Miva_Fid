import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// URLs officielles et version des documents juridiques hébergés sur la landing page.
class LegalConstants {
  LegalConstants._();

  static const String currentLegalVersion = '1.0';

  static const String landingBaseUrl = String.fromEnvironment(
    'LANDING_BASE_URL',
    defaultValue: 'https://mivafid-landingpage.vercel.app',
  );

  static String get privacyUrl => '$landingBaseUrl/confidentialite';
  static String get termsUrl => '$landingBaseUrl/conditions-utilisation';

  static Future<bool> openPrivacyPolicy() => _openExternal(privacyUrl);
  static Future<bool> openTermsOfUse() => _openExternal(termsUrl);

  static Future<bool> _openExternal(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return false;
    try {
      return await launchUrl(
        uri,
        mode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}
