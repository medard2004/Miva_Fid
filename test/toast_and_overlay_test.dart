import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miva_fid/core/router/app_router.dart';
import 'package:miva_fid/core/router/client_router.dart';
import 'package:miva_fid/core/router/merchant_router.dart';
import 'package:miva_fid/core/services/app_notification_service.dart';
import 'package:miva_fid/core/utils/loading_overlay_service.dart';
import 'package:toastification/toastification.dart';

void main() {
  tearDown(() async {
    AppNotificationService.dismissAll(delayForAnimation: false);
    toastification.managers.clear();
    await LoadingOverlayService.hide();
    AppNotificationService.navigatorKey = rootNavigatorKey;
    LoadingOverlayService.navigatorKey = rootNavigatorKey;
  });

  Future<void> pumpToast(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets(
      'AppNotificationService et LoadingOverlayService affichent les erreurs sur Client PWA (clientNavigatorKey)',
      (tester) async {
    AppNotificationService.navigatorKey = clientNavigatorKey;
    LoadingOverlayService.navigatorKey = clientNavigatorKey;

    await tester.pumpWidget(
      ToastificationWrapper(
        config: AppNotificationService.defaultWrapperConfig,
        child: MaterialApp(
          navigatorKey: clientNavigatorKey,
          home: const Scaffold(body: Text('Client Home')),
        ),
      ),
    );

    AppNotificationService.showError('Identifiants client incorrects.');
    await pumpToast(tester);

    expect(find.text('Identifiants client incorrects.'), findsOneWidget);

    AppNotificationService.dismissAll(delayForAnimation: false);
    await tester.pumpAndSettle();

    LoadingOverlayService.show(message: 'Chargement client...');
    await tester.pump();
    expect(find.text('Chargement client...'), findsOneWidget);

    await LoadingOverlayService.hide();
    await tester.pumpAndSettle();
  });

  testWidgets(
      'AppNotificationService et LoadingOverlayService affichent les erreurs et toasts push sur Marchand PWA (merchantNavigatorKey)',
      (tester) async {
    AppNotificationService.navigatorKey = merchantNavigatorKey;
    LoadingOverlayService.navigatorKey = merchantNavigatorKey;

    await tester.pumpWidget(
      ToastificationWrapper(
        config: AppNotificationService.defaultWrapperConfig,
        child: MaterialApp(
          navigatorKey: merchantNavigatorKey,
          home: const Scaffold(body: Text('Merchant Home')),
        ),
      ),
    );

    AppNotificationService.showError('Erreur serveur marchand.');
    await pumpToast(tester);

    expect(find.text('Erreur serveur marchand.'), findsOneWidget);

    AppNotificationService.dismissAll(delayForAnimation: false);
    await tester.pumpAndSettle();

    AppNotificationService.showCampaign(
      title: 'Offre spéciale',
      body: '-20% aujourd’hui',
      campaignId: '99',
    );
    await pumpToast(tester);

    expect(find.text('Offre spéciale'), findsOneWidget);
    expect(find.text('-20% aujourd’hui'), findsOneWidget);

    AppNotificationService.dismissAll(delayForAnimation: false);
    await tester.pumpAndSettle();
  });

  testWidgets(
      'AppNotificationService supporte tous les types (success, error, warning, info) sans doublon immédiat',
      (tester) async {
    await tester.pumpWidget(
      ToastificationWrapper(
        config: AppNotificationService.defaultWrapperConfig,
        child: MaterialApp(
          navigatorKey: rootNavigatorKey,
          home: const Scaffold(body: Text('Root Home')),
        ),
      ),
    );

    AppNotificationService.showSuccess('Opération réussie');
    AppNotificationService.showSuccess('Opération réussie'); // Doublon ignoré
    await pumpToast(tester);

    expect(find.text('Opération réussie'), findsOneWidget);

    AppNotificationService.showWarning('Attention requise');
    await pumpToast(tester);
    expect(find.text('Attention requise'), findsOneWidget);

    AppNotificationService.dismissAll(delayForAnimation: false);
    await tester.pumpAndSettle();

    AppNotificationService.showInfo('Information utile');
    await pumpToast(tester);
    expect(find.text('Information utile'), findsOneWidget);

    AppNotificationService.dismissAll(delayForAnimation: false);
    await tester.pumpAndSettle();
  });

  testWidgets(
      'AppNotificationService.showError remplace immédiatement un toast info actif',
      (tester) async {
    AppNotificationService.navigatorKey = clientNavigatorKey;
    await tester.pumpWidget(
      ToastificationWrapper(
        config: AppNotificationService.defaultWrapperConfig,
        child: MaterialApp(
          navigatorKey: clientNavigatorKey,
          home: const Scaffold(body: Text('Home')),
        ),
      ),
    );

    AppNotificationService.showInfo('Info temporaire');
    await pumpToast(tester);
    expect(find.text('Info temporaire'), findsOneWidget);

    AppNotificationService.showError('Erreur critique immédiate');
    await pumpToast(tester);

    expect(find.text('Info temporaire'), findsNothing);
    expect(find.text('Erreur critique immédiate'), findsOneWidget);

    AppNotificationService.dismissAll(delayForAnimation: false);
    await tester.pumpAndSettle();
  });
}
