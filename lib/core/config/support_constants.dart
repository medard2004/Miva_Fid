import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Coordonnées officielles d'assistance et de support MivaFid (DigitalVision).
class SupportConstants {
  SupportConstants._();

  static const String email = 'digitalvisiontg@gmail.com';
  static const String whatsappMivaFidDigits = '22872957562';
  static const String whatsappDigitalVisionDigits = '22872801075';
  static const String whatsappMivaFidDisplay = '+228 72 95 75 62';
  static const String whatsappDigitalVisionDisplay = '+228 72 80 10 75';
  static const String phone = '+22872957562';

  static Future<bool> openWhatsApp({
    required String message,
    String digits = whatsappMivaFidDigits,
  }) async {
    final uri = Uri.parse(
      'https://wa.me/$digits?text=${Uri.encodeComponent(message)}',
    );
    return _launch(uri, external: true);
  }

  static Future<bool> openEmail({
    required String subject,
    String? body,
  }) async {
    final params = <String, String>{
      'subject': subject,
      if (body != null && body.isNotEmpty) 'body': body,
    };
    final query = params.entries
        .map((e) =>
            '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
        .join('&');
    final uri = Uri.parse('mailto:$email?$query');
    return _launch(uri);
  }

  static Future<bool> openPhone({String phoneNumber = phone}) async {
    final uri = Uri(scheme: 'tel', path: phoneNumber);
    return _launch(uri);
  }

  static Future<bool> _launch(Uri uri, {bool external = false}) async {
    try {
      return await launchUrl(
        uri,
        mode: external && !kIsWeb
            ? LaunchMode.externalApplication
            : LaunchMode.platformDefault,
      );
    } catch (_) {
      return false;
    }
  }
}
