import 'package:denge/screens/diary/barcode_screen.dart';
import 'package:denge/data/product_lookup.dart';
import 'package:denge/widgets/liquid_glass_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'manual code validates then returns catalog code without camera',
    (tester) async {
      String? code;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  code = await showLiquidGlassBottomSheet<String>(
                    context: context,
                    builder: (_) => const BarcodeInput(),
                  );
                },
                child: const Text('Tara'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Tara'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '123');
      await tester.tap(find.text('Ürünü bul'));
      await tester.pumpAndSettle();
      expect(find.text('8, 12, 13 veya 14 rakam gir.'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '8690504041218');
      await tester.tap(find.text('Ürünü bul'));
      await tester.pumpAndSettle();
      expect(code, '8690504041218');
      final product = await lookupBarcode(code!);
      expect((product as ProductFound).food.name, 'Ayran (Şişe)');
    },
  );
}
