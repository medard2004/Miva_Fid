import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miva_fid/core/api/core/api_exceptions.dart';
import 'package:miva_fid/core/api/repositories/merchant_auth_repository.dart';
import 'package:miva_fid/core/services/connectivity_service.dart';
import 'package:miva_fid/core/widgets/merchant_offline_error_widget.dart';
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

class _RecoveringSmsNotifier extends SmsNotifier {
  int attempts = 0;

  @override
  Future<List<CampaignModel>> build() async {
    attempts++;
    if (attempts == 1) {
      throw NetworkException('timeout');
    }
    return [
      CampaignModel(
        id: '2',
        merchantId: '1',
        type: 'promotion',
        title: 'Promo récupérée',
        message: 'Message OK',
        recipientType: 'all',
        recipientsCount: 5,
        status: 'sent',
        createdAt: DateTime(2026, 12, 5),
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

  testWidgets('SmsCampaignScreen auto-retries when provider starts in error',
      (tester) async {
    final container = ProviderContainer(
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
        smsNotifierProvider.overrideWith(() => _RecoveringSmsNotifier()),
      ],
    );
    addTearDown(container.dispose);

    // Simule un échec initial lors du pré-chauffage avant l'affichage de l'écran.
    try {
      await container.read(smsNotifierProvider.future);
    } catch (_) {}
    expect(container.read(smsNotifierProvider).hasError, isTrue);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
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
    expect(find.text('Promo récupérée'), findsOneWidget);
  });

  testWidgets(
      'MerchantOfflineErrorWidget distinguishes online timeout vs offline',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isOfflineProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: MerchantOfflineErrorWidget(
              error: NetworkException('timeout', code: 'receiveTimeout'),
              title: 'Campagnes indisponibles',
              onRetry: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('momentanément inaccessible'), findsOneWidget);
    expect(find.textContaining('sans connexion internet'), findsNothing);
    expect(find.text('Réf. : receiveTimeout'), findsOneWidget);
  });

  testWidgets(
      'MerchantOfflineErrorWidget treats ServerException as server error even if message contains connection',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isOfflineProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: MerchantOfflineErrorWidget(
              error: ServerException('SQLSTATE connection refused', statusCode: 500),
              title: 'Campagnes indisponibles',
              onRetry: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Une difficulté temporaire'), findsOneWidget);
    expect(find.text('Réf. : HTTP_500'), findsOneWidget);
  });

  test('CampaignModel.fromJson handles non-int numeric counts safely', () {
    final model = CampaignModel.fromJson({
      'id': 42,
      'type': 'promotion',
      'title': 'Test',
      'message': 'Body',
      'recipients_count': '12',
      'delivered_count': 8.0,
      'failed_count': null,
      'draft_step': '2',
      'status': 'sent',
      'created_at': '2026-12-05T10:00:00Z',
    });
    expect(model.id, '42');
    expect(model.recipientsCount, 12);
    expect(model.deliveredCount, 8);
    expect(model.failedCount, 0);
    expect(model.draftStep, 2);
  });
}
