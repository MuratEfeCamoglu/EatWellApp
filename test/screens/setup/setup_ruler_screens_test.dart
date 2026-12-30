import 'package:denge/data/app_state.dart';
import 'package:denge/router.dart';
import 'package:denge/screens/setup/setup_height_screen.dart';
import 'package:denge/screens/setup/setup_weight_screen.dart';
import 'package:denge/theme/app_theme.dart';
import 'package:denge/widgets/measurement_ruler_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(
    () => AppState.instance.draft = SetupDraft()
      ..heightCm = 170
      ..weightKg = 70,
  );

  Future<void> pumpScreen(
    WidgetTester tester,
    Widget screen, {
    bool dark = false,
    double scale = 1,
  }) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: screen,
        routes: {
          AppRoutes.setupActivity: (_) =>
              const Scaffold(body: Text('Sonraki adım')),
        },
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final dark in [false, true]) {
    for (final screen in [
      const SetupHeightScreen(),
      const SetupWeightScreen(),
    ]) {
      testWidgets(
        'numbered ruler screen fits large text, ${screen.runtimeType}, dark=$dark',
        (tester) async {
          await pumpScreen(tester, screen, dark: dark, scale: 2);
          await tester.scrollUntilVisible(
            find.byType(MeasurementRulerPicker),
            150,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('Devam'), findsOneWidget);
        },
      );
    }
  }

  for (final (age, text) in [
    (18, 'Olması gereken aralık: 18,5 – 24,9'),
    (17, '18 yaşından küçüklerde uygun aralık yaşa ve cinsiyete göre değişir.'),
  ]) {
    testWidgets('body mass index shows its reference at age $age', (
      tester,
    ) async {
      AppState.instance.draft.age = age;
      await pumpScreen(tester, const SetupWeightScreen());
      expect(find.text('Vücut kitle indeksin: 24,2'), findsOneWidget);
      expect(find.text(text), findsOneWidget);
    });
  }

  testWidgets(
    'weight unit toggle preserves kilograms and ruler selection is saved on continue',
    (tester) async {
      await pumpScreen(tester, const SetupWeightScreen());
      await tester.tap(find.text('lb'));
      await tester.pumpAndSettle();
      expect(find.text('154,3'), findsOneWidget);
      expect(AppState.instance.draft.weightKg, 70);
      await tester.ensureVisible(find.byType(MeasurementRulerPicker));
      await tester.drag(
        find.byType(MeasurementRulerPicker),
        const Offset(-90, 0),
      );
      await tester.pumpAndSettle();
      final ruler = tester.widget<MeasurementRulerPicker>(
        find.byType(MeasurementRulerPicker),
      );
      expect(ruler.value, greaterThan(70));
      expect(AppState.instance.draft.weightKg, 70);
      await tester.tap(find.text('Devam'));
      await tester.pumpAndSettle();
      expect(AppState.instance.draft.weightKg, ruler.value);
      expect(find.text('Sonraki adım'), findsOneWidget);
    },
  );
}
