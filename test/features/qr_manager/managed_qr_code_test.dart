import 'package:flutter_test/flutter_test.dart';
import 'package:miva_fid/features/qr_manager/models/managed_qr_code.dart';
import 'package:miva_fid/features/qr_manager/data/qr_manager_repository.dart';

void main() {
  group('ManagedQrCode Model Tests', () {
    test('Correctly identifies destination types from URL', () {
      expect(
        QrDestinationType.detect('https://mivafid.app/#/client/onboarding/join?code=RESTO123'),
        equals(QrDestinationType.mivaFidProgram),
      );

      expect(
        QrDestinationType.detect('https://g.page/r/Cb923xYz/review'),
        equals(QrDestinationType.googleReview),
      );

      expect(
        QrDestinationType.detect('https://search.google.com/local/writereview?placeid=ChIJ...'),
        equals(QrDestinationType.googleReview),
      );

      expect(
        QrDestinationType.detect('https://instagram.com/restaurant_festin'),
        equals(QrDestinationType.socialMedia),
      );

      expect(
        QrDestinationType.detect('https://mon-menu-pdf.com/menu.pdf'),
        equals(QrDestinationType.customUrl),
      );
    });

    test('Correctly serializes and deserializes ManagedQrCode to/from JSON', () {
      final now = DateTime(2026, 11, 30, 12, 0);
      final qr = ManagedQrCode(
        id: 'qr_test_123',
        code: 'MVF-9K2X',
        batchId: 'LOT-TEST-A',
        status: QrCodeStatus.assigned,
        targetUrl: 'https://mivafid.app/#/client/onboarding/join?code=RESTO999',
        merchantId: 'm_100',
        merchantName: 'Chez Toto',
        locationLabel: 'Comptoir caisse',
        notes: 'Sticker 65mm',
        createdAt: now,
        configuredAt: now,
        configuredByStaffId: 'staff_1',
        configuredByStaffName: 'Agent Miva',
        scanCount: 15,
        lastScannedAt: now,
      );

      final json = qr.toJson();
      expect(json['id'], equals('qr_test_123'));
      expect(json['code'], equals('MVF-9K2X'));
      expect(json['status'], equals('assigned'));
      expect(json['target_url'], contains('RESTO999'));

      final restored = ManagedQrCode.fromJson(json);
      expect(restored.id, equals(qr.id));
      expect(restored.code, equals(qr.code));
      expect(restored.status, equals(QrCodeStatus.assigned));
      expect(restored.isConfigured, isTrue);
      expect(restored.destinationType, equals(QrDestinationType.mivaFidProgram));
      expect(restored.scanCount, equals(15));
      expect(restored.buildRedirectUrl(), endsWith('/q/MVF-9K2X'));
      expect(
        restored.buildRedirectUrl(baseUrl: 'https://mivafid.app'),
        equals('https://mivafid.app/q/MVF-9K2X'),
      );
    });

    test('Short code generation does not contain ambiguous characters', () {
      for (int i = 0; i < 100; i++) {
        final code = QrManagerRepository.generateShortCode();
        expect(code.startsWith('MVF-'), isTrue);
        expect(code.length, equals(8)); // "MVF-" (4) + 4 chars = 8
        // Pas de 0, O, 1, I
        expect(code.contains('0'), isFalse);
        expect(code.contains('O'), isFalse);
        expect(code.contains('1'), isFalse);
        expect(code.contains('I'), isFalse);
      }
    });

    test('Status transitions work properly with copyWith', () {
      final now = DateTime.now();
      final virgin = ManagedQrCode(
        id: 'qr_virgin',
        code: 'MVF-42AA',
        batchId: 'LOT-TEST',
        status: QrCodeStatus.unassigned,
        createdAt: now,
      );

      expect(virgin.isConfigured, isFalse);
      expect(virgin.status, equals(QrCodeStatus.unassigned));

      final assigned = virgin.copyWith(
        status: QrCodeStatus.assigned,
        targetUrl: 'https://example.com/menu',
        merchantName: 'Brasserie',
      );

      expect(assigned.isConfigured, isTrue);
      expect(assigned.status, equals(QrCodeStatus.assigned));
      expect(assigned.destinationType, equals(QrDestinationType.customUrl));

      final revoked = assigned.copyWith(
        status: QrCodeStatus.revoked,
      );

      expect(revoked.status, equals(QrCodeStatus.revoked));
      expect(revoked.isConfigured, isFalse);
    });
  });
}
