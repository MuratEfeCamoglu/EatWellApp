import 'dart:async';

import 'package:denge/data/app_state.dart';
import 'package:denge/data/models.dart';
import 'package:denge/screens/search/search_screen.dart';
import 'package:denge/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
  testWidgets('a scan records the barcode only after confirming the meal', (
    tester,
  ) async {
    const code = '8690504041218';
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
        barcodes: [Barcode(rawValue: code, format: BarcodeFormat.code128)],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ayran (Şişe)'), findsOneWidget);
    expect(state.todayEntries, isEmpty);

    await tester.tap(find.text('Miktar seç'));
    await tester.pumpAndSettle();
    expect(state.todayEntries, isEmpty);
    await tester.tap(find.textContaining('Öğle yemeğine ekle'));
    await tester.pumpAndSettle();

    final entry = state.todayEntries.single;
    expect(entry.foodName, 'Ayran (Şişe)');
    expect(entry.meal, MealType.lunch);
    expect(entry.kcal, 38);
    expect(entry.source, FoodLogSource.barcode);
    expect(entry.sourceRef, code);
  });
}
