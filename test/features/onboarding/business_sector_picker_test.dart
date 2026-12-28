import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miva_fid/features/onboarding/utils/commerce_icons.dart';
import 'package:miva_fid/features/onboarding/widgets/business_sector_picker_field.dart';

void main() {
  testWidgets('displays all 9 business sectors and selects one without subcategories', (tester) async {
    String? selected;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return BusinessSectorPickerField(
                value: selected,
                onChanged: (v) => setState(() => selected = v),
              );
            },
          ),
        ),
      ),
    );

    expect(find.text("Sélectionnez un secteur d'activité"), findsOneWidget);

    await tester.tap(find.text("Sélectionnez un secteur d'activité"));
    await tester.pumpAndSettle();

    expect(kBusinessSectors.length, 9);
    for (final sector in kBusinessSectors) {
      await tester.scrollUntilVisible(
        find.text(sector),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text(sector), findsOneWidget);
    }

    await tester.tap(find.text('Sport et fitness'));
    await tester.pumpAndSettle();

    expect(selected, 'Sport et fitness');
    expect(find.text('Sport et fitness'), findsOneWidget);
  });

  testWidgets('preserves historical category display on existing establishments', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BusinessSectorPickerField(
            value: 'Pâtisserie',
            onChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Pâtisserie'), findsOneWidget);
  });
}
