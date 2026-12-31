import 'dart:async';

import 'package:denge/data/app_state.dart';
import 'package:denge/data/models.dart';
import 'package:denge/screens/diary/barcode_screen.dart';
import 'package:denge/screens/food/custom_food_screen.dart';
import 'package:denge/screens/search/search_screen.dart';
import 'package:denge/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestScanner extends MobileScannerPlatform {
  Rect? window;
  @override
  Future<void> updateScanWindow(Rect? window) async {
    this.window = window;
  }

  final captures = StreamController<BarcodeCapture?>.broadcast();

  @override
  Stream<BarcodeCapture?> get barcodesStream => captures.stream;

  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();

  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();

  @override
  Future<MobileScannerViewAttributes> start(StartOptions options) async =>
      const MobileScannerViewAttributes(
        cameraDirection: CameraFacing.back,
        currentTorchMode: TorchState.unavailable,
        size: Size(640, 480),
      );

  @override
  Widget buildCameraView() => const SizedBox.expand();

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  for (final offline in [false, true]) {
    testWidgets(
      'manual barcode recovers from lookup errors (offline=$offline)',
      (tester) async {
        const code = '9999999999999';
        tester.view
          ..physicalSize = const Size(360, 800)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        final state = AppState.forTesting();
        addTearDown(state.dispose);
        await tester.runAsync(() => state.load());
        final original = MobileScannerPlatform.instance;
        final scanner = _TestScanner();
        MobileScannerPlatform.instance = scanner;
        addTearDown(() {
          MobileScannerPlatform.instance = original;
          return scanner.captures.close();
        });

        var requests = 0;
        await http.runWithClient(
          () async {
            await tester.pumpWidget(
              ChangeNotifierProvider.value(
                value: state,
                child: MaterialApp(
                  theme: AppTheme.dark(),
                  home: const BarcodeScreen(initialMeal: MealType.lunch),
                ),
              ),
            );
            await tester.pump(const Duration(milliseconds: 300));
            await tester.tap(find.text('Barkodu elle gir'));
            await tester.pump(const Duration(milliseconds: 350));
            await tester.enterText(find.byType(TextFormField), code);
            await tester.testTextInput.receiveAction(TextInputAction.done);
            await tester.pumpAndSettle();

            if (offline) {
              expect(find.text('Ürün bilgisi alınamadı'), findsOneWidget);
              expect(
                find.textContaining('İnternet bağlantısı yok'),
                findsOneWidget,
              );
              expect(state.todayEntries, isEmpty);
              await tester.tap(find.text('Tekrar dene'));
              await tester.pumpAndSettle();
            }

            expect(requests, offline ? 2 : 1);
            expect(find.text('Ürün bulunamadı'), findsOneWidget);
            expect(state.todayEntries, isEmpty);
            await tester.tap(find.text('Bu ürünü kendin ekle'));
            await tester.pumpAndSettle();
            final form = tester.widget<CustomFoodScreen>(
              find.byType(CustomFoodScreen),
            );
            expect(form.barcode, code);
            expect(form.initialMeal, MealType.lunch);
            expect(state.todayEntries, isEmpty);
          },
          () => MockClient((request) async {
            expect(request.url.path, '/api/v2/product/$code.json');
            requests++;
            if (offline && requests == 1) throw http.ClientException('offline');
            return http.Response('{"status":0}', 404);
          }),
        );
      },
    );
  }

  testWidgets('a scan records the barcode only after confirming the meal', (
    tester,
  ) async {
    const code = '5449000000996';
    SharedPreferences.setMockInitialValues({});
    final state = AppState.forTesting();
    await tester.runAsync(() => state.load());

    final original = MobileScannerPlatform.instance;
    final scanner = _TestScanner();
    MobileScannerPlatform.instance = scanner;
    addTearDown(() {
      MobileScannerPlatform.instance = original;
      return scanner.captures.close();
    });

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const SearchScreen(initialMeal: MealType.lunch),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Barkod tara'));
    // The scanner sweep animates until a code is captured.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(scanner.window, isNotNull);
    expect(scanner.window!.width, lessThan(1));
    expect(find.text('Barkodu elle gir'), findsOneWidget);
    scanner.captures.add(
      const BarcodeCapture(
        barcodes: [
          Barcode(
            rawValue: 'https://example.com',
            format: BarcodeFormat.qrCode,
          ),
        ],
      ),
    );
    await tester.pump();
    expect(find.text('Barkodu elle gir'), findsOneWidget);

    scanner.captures.add(
      const BarcodeCapture(
        barcodes: [Barcode(rawValue: code, format: BarcodeFormat.ean13)],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Coca-Cola Original (330 ml)'), findsOneWidget);
    expect(state.todayEntries, isEmpty);

    await tester.tap(find.text('Miktar seç'));
    await tester.pumpAndSettle();
    expect(state.todayEntries, isEmpty);
    final amount = find.byKey(const ValueKey('enter-amount'));
    await tester.ensureVisible(amount);
    await tester.tap(amount);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '330');
    await tester.tap(find.text('Uygula'));
    await tester.pumpAndSettle();
    expect(state.todayEntries, isEmpty);
    final confirm = find.textContaining('Öğle yemeğine ekle');
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pumpAndSettle();

    final entry = state.todayEntries.single;
    expect(entry.foodName, 'Coca-Cola Original (330 ml)');
    expect(entry.meal, MealType.lunch);
    expect(entry.kcal, 139);
    expect(entry.servingLabel, '100 ml');
    expect(entry.amount, 3.3);
    expect(entry.carbsG, closeTo(34.98, 0.00001));
    final reopened = AppState.forTesting();
    addTearDown(reopened.dispose);
    await tester.runAsync(() => reopened.load());
    expect(reopened.recentProducts.single.code, code);
    expect(reopened.recentProducts.single.amount, 3.3);
    expect(entry.source, FoodLogSource.barcode);
    expect(entry.sourceRef, code);
  });
}
