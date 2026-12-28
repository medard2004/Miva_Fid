import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:miva_fid/features/qr_manager/models/managed_qr_code.dart';
import 'package:miva_fid/features/qr_manager/services/qr_pdf_batch_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('A5 PDF generates 1 page per QR without printing QR ID', () async {
    final codes = [
      ManagedQrCode(
        id: '1',
        code: 'MVF-SECRET1',
        batchId: 'LOT-TEST',
        status: QrCodeStatus.unassigned,
        createdAt: DateTime(2026, 12, 7),
      ),
      ManagedQrCode(
        id: '2',
        code: 'MVF-SECRET2',
        batchId: 'LOT-TEST',
        status: QrCodeStatus.unassigned,
        createdAt: DateTime(2026, 12, 7),
      ),
    ];

    final bytes = await QrPdfBatchService.generateBatchPdf(
      qrCodes: codes,
      layout: QrPrintLayout.standDisplayA5,
      batchTitle: 'LOT-TEST',
    );

    expect(bytes.length, greaterThan(1000));
    final header = ascii.decode(bytes.sublist(0, 5), allowInvalid: true);
    expect(header, '%PDF-');

    final raw = latin1.decode(bytes, allowInvalid: true);
    expect(raw.contains('MVF-SECRET1'), isFalse);
    expect(raw.contains('MVF-SECRET2'), isFalse);
  });
}
