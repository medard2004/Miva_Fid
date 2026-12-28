import 'package:flutter_test/flutter_test.dart';
import 'package:miva_fid/features/qr_manager/providers/qr_admin_auth_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QrAdminAuthProvider Tests', () {
    test('Successful login with valid admin credentials', () async {
      final notifier = QrAdminAuthNotifier();

      expect(notifier.state.isAuthenticated, isFalse);

      final ok = await notifier.login('qrcodeadmin@gmail.com', 'Othnelio@0812');
      expect(ok, isTrue);
      expect(notifier.state.isAuthenticated, isTrue);
      expect(notifier.state.email, equals('qrcodeadmin@gmail.com'));
      expect(notifier.state.errorMessage, isNull);
    });

    test('Case insensitivity and trimming on email and password', () async {
      final notifier = QrAdminAuthNotifier();

      final ok = await notifier.login('  QRCodeAdmin@GMAIL.COM  ', ' Othnelio@0812 ');
      expect(ok, isTrue);
      expect(notifier.state.isAuthenticated, isTrue);
    });

    test('Failed login with invalid credentials', () async {
      final notifier = QrAdminAuthNotifier();

      final ok = await notifier.login('qrcodeadmin@gmail.com', 'mauvaismotdepasse');
      expect(ok, isFalse);
      expect(notifier.state.isAuthenticated, isFalse);
      expect(notifier.state.errorMessage, isNotNull);
    });

    test('Logout clears the session', () async {
      final notifier = QrAdminAuthNotifier();

      await notifier.login('qrcodeadmin@gmail.com', 'Othnelio@0812');
      expect(notifier.state.isAuthenticated, isTrue);

      await notifier.logout();
      expect(notifier.state.isAuthenticated, isFalse);
    });
  });
}
