import 'package:denge/data/app_state.dart';
import 'package:denge/data/health_consent.dart';
import 'package:denge/router.dart';
import 'package:denge/screens/auth/health_consent_screen.dart';
import 'package:denge/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpScreen(
  WidgetTester tester, {
  ThemeData? theme,
  double textScale = 1.0,
  AllergyProfile? initialAllergies,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(320, 640),
          textScaler: TextScaler.linear(textScale),
        ),
        child: HealthConsentScreen(initialAllergies: initialAllergies),
      ),
      routes: {
        AppRoutes.setupGender: (_) => const Scaffold(body: Text('setup')),
      },
    ),
  );
}

ElevatedButton _continueButton(WidgetTester tester) =>
    tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Devam'));

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState.instance.load();
    AppState.instance
      ..allergies = AllergyProfile.none
      ..consent = null;
  });

  testWidgets('the notice separates local data and cloud backup', (
    tester,
  ) async {
    await _pumpScreen(tester, textScale: 1.8);
    final notice = find.text('Aydınlatma metnini oku');
    await tester.ensureVisible(notice);
    await tester.tap(notice);
    await tester.pumpAndSettle();

    expect(find.text(kPrivacyNotice), findsOneWidget);
    expect(find.textContaining('ayrı bulut yedekleme onayı'), findsOneWidget);
    expect(find.textContaining('YER TUTUCU'), findsNothing);
    expect(AppState.instance.hasConsent, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Devam is disabled until consent is ticked', (tester) async {
    await _pumpScreen(tester);
    expect(_continueButton(tester).onPressed, isNull);

    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    expect(_continueButton(tester).onPressed, isNotNull);
  });

  testWidgets('saves allergies + consent and opens the setup wizard', (
    tester,
  ) async {
    await _pumpScreen(tester);
    await tester.tap(find.text('Gluten'));
    await tester.enterText(find.byType(TextField), 'çilek');
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.text('Devam'));
    await tester.pumpAndSettle();

    expect(find.text('setup'), findsOneWidget);
    final state = AppState.instance;
    expect(state.allergies.allergens, {Allergen.gluten});
    expect(state.allergies.otherNote, 'çilek');
    expect(state.consent?.version, kConsentVersion);

    // Survives a restart.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('user_allergies'), ['gluten']);
    await state.load();
    expect(state.hasConsent, isTrue);
    expect(state.allergies.allergens, {Allergen.gluten});
  });

  testWidgets(
    'saves answers carried from the registration form only after consent',
    (tester) async {
      await _pumpScreen(
        tester,
        initialAllergies: AllergyProfile(
          allergens: {Allergen.gluten},
          otherNote: 'çilek',
        ),
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('user_allergies'), isNull);
      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.tap(find.text('Devam'));
      await tester.pumpAndSettle();

      expect(AppState.instance.allergies.allergens, {Allergen.gluten});
      expect(AppState.instance.allergies.otherNote, 'çilek');
      expect(prefs.getStringList('user_allergies'), ['gluten']);
      expect(prefs.getString('user_allergy_note'), 'çilek');
    },
  );

  testWidgets('registration answers can be reviewed and edited', (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      initialAllergies: AllergyProfile(
        allergens: {Allergen.gluten},
        otherNote: 'çilek',
      ),
    );

    expect(find.text('Alerji yanıtların'), findsOneWidget);
    expect(find.text('Gluten'), findsOneWidget);
    expect(find.text('Diğer: çilek'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.text('Düzenle'));
    await tester.pump();

    expect(find.byType(TextField), findsOneWidget);
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Gluten'))
          .selected,
      isTrue,
    );
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'çilek',
    );
  });

  testWidgets('"Alerjim yok" clears selected allergens', (tester) async {
    await _pumpScreen(tester);
    await tester.tap(find.text('Susam'));
    await tester.pump();
    await tester.tap(find.text('Alerjim yok'));
    await tester.pump();
    final chip = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Susam'),
    );
    expect(chip.selected, isFalse);
  });

  for (final dark in [false, true]) {
    testWidgets('no overflow at "Çok büyük" text (dark: $dark)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pumpScreen(
        tester,
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        textScale: TextScaleOption.extraLarge.scale,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
