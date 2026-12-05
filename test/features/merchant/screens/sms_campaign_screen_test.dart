import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miva_fid/core/api/repositories/merchant_auth_repository.dart';
import 'package:miva_fid/features/merchant/models/restaurant_account.dart';
import 'package:miva_fid/features/merchant/providers/merchant_auth_provider.dart';
import 'package:miva_fid/features/merchant/providers/sms_provider.dart';
import 'package:miva_fid/features/merchant/screens/sms_campaign_screen.dart';
import 'package:miva_fid/l10n/gen/app_localizations.dart';
import 'package:miva_fid/models/campaign_model.dart';

class _FakeRepo implements MerchantAuthRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMerchantAuthNotifier extends MerchantAuthNotifier {
  _FakeMerchantAuthNotifier(MerchantAuthState initial) : super(_FakeRepo()) {
    state = initial;
  }
}

class _FakeSmsNotifier extends SmsNotifier {
  @override
  Future<List<CampaignModel>> build() async {
    return [
      CampaignModel(
        id: '1',
        merchantId: '1',
        type: 'promotion',
        title: 'Promo test',
        message: 'Message test',
        recipientType: 'all',
        recipientsCount: 10,
        status: 'sent',
        createdAt: DateTime(2026, 12, 1),
      ),
    ];
  }
}

void main() {
  testWidgets('SmsCampaignScreen renders without throwing', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          merchantAuthProvider.overrideWith(
            (_) => _FakeMerchantAuthNotifier(
              const MerchantAuthState(
                isAuthenticated: true,
                restaurant: RestaurantAccount(
                  id: '1',
                  uuid: 'u1',
                  email: 'a@b.com',
                  name: 'Resto',
                ),
              ),
            ),
          ),
          smsNotifierProvider.overrideWith(() => _FakeSmsNotifier()),
        ],
        child: const MaterialApp(
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: SmsCampaignScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Promo test'), findsOneWidget);
  });
}
