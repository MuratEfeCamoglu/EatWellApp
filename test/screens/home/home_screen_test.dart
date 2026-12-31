import 'package:denge/screens/diary/diary_screen.dart';
import 'package:denge/data/app_state.dart';
import 'package:denge/data/mock_data.dart';
import 'package:denge/data/models.dart';
import 'package:denge/screens/home/home_screen.dart';
import 'package:denge/screens/main_shell.dart';
import 'package:denge/theme/app_theme.dart';
import 'package:denge/widgets/liquid_glass_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = AppState.forTesting()..clock = (() => DateTime(2026, 10, 21, 12));
    await state.load();
  });

  Future<void> pumpHome(
    WidgetTester tester,
    Widget home, {
    double width = 360,
    bool dark = false,
    double textScale = 1.0,
  }) async {
    tester.view
      ..physicalSize = Size(width * 3, 2400)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: home,
          routes: {
            '/search': (_) =>
                const Scaffold(body: Text('Yiyecek arama ekranı')),
          },
        ),
      ),
    );
  }

  testWidgets('home greeting uses the local hour, including on resume', (
    tester,
  ) async {
    var hour = 8;
    state.clock = () => DateTime(2026, 10, 21, hour);
    state.user = state.user.copyWith(name: 'Deniz Test');
    await pumpHome(tester, const HomeScreen());
    expect(find.text('Günaydın, Deniz'), findsOneWidget);

    for (final (nextHour, greeting) in [
      (12, 'İyi günler, Deniz'),
      (18, 'İyi akşamlar, Deniz'),
      (23, 'İyi geceler, Deniz'),
    ]) {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      hour = nextHour;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text(greeting), findsOneWidget);
    }
  });

  for (final dark in [false, true]) {
    testWidgets('Tabs keep the same app theme (dark=$dark)', (tester) async {
      await pumpHome(tester, const MainShell(), dark: dark);
      final expectedBackground = dark
          ? const Color(0xFF0C0C0E)
          : const Color(0xFFF5F8F4);
      final navigation = find.byType(LiquidGlassNavigationBar);

      void expectPalette(Finder screen) {
        expect(
          Theme.of(tester.element(screen)).scaffoldBackgroundColor,
          expectedBackground,
        );
        expect(
          Theme.of(tester.element(navigation)).scaffoldBackgroundColor,
          expectedBackground,
        );
      }

      expectPalette(find.text('Bugünkü kaloriler'));
      await tester.tap(find.byTooltip('Günlük'));
      await tester.pumpAndSettle();
      expectPalette(find.byType(DiaryScreen, skipOffstage: false));
    });
  }

  testWidgets('the streak text follows what is logged', (tester) async {
    var now = DateTime(2026, 10, 21, 12);
    state.clock = () => now;
    await pumpHome(tester, const HomeScreen());
    expect(find.text('Bugün bir yemek kaydet, serini başlat.'), findsOneWidget);

    await state.addFoodToMeal(MealType.breakfast, MockData.searchResults.first, 1);
    await tester.pumpAndSettle();
    expect(find.text('Bugünü kaydettin, serin devam ediyor.'), findsOneWidget);

    now = DateTime(2026, 10, 22, 12);
    await state.rollOverDayIfNeeded();
    await tester.pumpAndSettle();
    expect(find.text('Bugünü de kaydet, seriyi koru.'), findsOneWidget);
  });

  testWidgets('the water goal accepts typed litres and 250 ml steps', (
    tester,
  ) async {
    await pumpHome(tester, const HomeScreen());
    final edit = find.byTooltip('Su hedefini düzenle');
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();

    final field = find.byType(TextField);
    final decrease = find.byTooltip('Hedefi 250 ml azalt');
    final increase = find.byTooltip('Hedefi 250 ml artır');
    expect(tester.getCenter(decrease).dy, tester.getCenter(field).dy);
    expect(tester.getCenter(increase).dy, tester.getCenter(field).dy);
    await tester.tap(increase);
    await tester.pump();
    expect(tester.widget<TextField>(field).controller!.text, '2,75');

    await tester.enterText(field, '0');
    await tester.tap(find.text('Kaydet'));
    await tester.pump();
    expect(find.text('0,25–12,5 L arasında bir değer gir.'), findsOneWidget);

    await tester.enterText(field, '1,85');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(state.waterGoalMl, 1850);
    expect(find.text('0 / 1,85 L'), findsOneWidget);

    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(field, '2.2');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(state.waterGoalMl, 2200);
  });

  testWidgets('compact water controls log past the goal at large text size', (
    tester,
  ) async {
    await state.setWaterGoalMl(250);
    await state.setWaterGlasses(1);
    await pumpHome(
      tester,
      const HomeScreen(),
      width: 320,
      dark: true,
      textScale: TextScaleOption.extraLarge.scale,
    );
    final add = find.byTooltip('Bir bardak ekle');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('2 bardak'), findsOneWidget);
    expect(find.text('0,5 / 0,25 L'), findsOneWidget);
    expect(find.text('%200'), findsOneWidget);

    await tester.tap(find.byTooltip('Bir bardak çıkar'));
    await tester.pump(const Duration(milliseconds: 1000));
    expect(state.waterGlasses, 1);

    final edit = find.byTooltip('Su hedefini düzenle');
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Günlük su hedefi'), findsOneWidget);
    expect(find.text('Kaydet'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('İptal'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(state.waterGoalMl, 250);
    expect(tester.takeException(), isNull);
  });

  testWidgets('week markers follow actual diary entries', (tester) async {
    await pumpHome(tester, const HomeScreen());
    await tester.ensureVisible(find.text('0 günlük seri!'));
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == '21 Ekim: bugün, kayıt yok',
      ),
      findsOneWidget,
    );

    await state.addFoodToMeal(
      MealType.breakfast,
      MockData.searchResults.first,
      1,
    );
    await tester.pump();

    expect(find.text('1 günlük seri!'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == '21 Ekim: kayıt var',
      ),
      findsOneWidget,
    );
  });

  // The water wave repaints on every frame, and each live backdrop filter is
  // then blurred again, so page content must not add filters of its own.
  testWidgets('only the floating navigation blurs its backdrop', (
    tester,
  ) async {
    Iterable<BackdropFilter> liveFilters(Finder scope) => tester
        .widgetList<BackdropFilter>(
          find.descendant(of: scope, matching: find.byType(BackdropFilter)),
        )
        .where((filter) => filter.enabled);

    await pumpHome(tester, const MainShell());
    await tester.pump();
    expect(liveFilters(find.byType(HomeScreen)), isEmpty);
    final navigation = liveFilters(find.byType(LiquidGlassNavigationBar));
    expect(navigation, hasLength(2));
    // Same key and same filter: the GPU blurs once for the bar and the button.
    expect(navigation.first.backdropGroupKey, isNotNull);
    expect(navigation.map((f) => f.backdropGroupKey).toSet(), hasLength(1));
    expect(navigation.map((f) => f.filter).toSet(), hasLength(1));
  });

  testWidgets('diary shortcut selects the diary tab', (tester) async {
    await pumpHome(tester, const MainShell());
    await tester.ensureVisible(find.text('Günlüğe git'));
    await tester.tap(find.text('Günlüğe git'));
    await tester.pump();

    expect(
      tester
          .widget<LiquidGlassNavigationBar>(
            find.byType(LiquidGlassNavigationBar),
          )
          .currentIndex,
      1,
    );
  });

  testWidgets('avatar and streak shortcuts open their tabs', (tester) async {
    await pumpHome(tester, const MainShell());
    await tester.tap(find.byTooltip('Profil'));
    await tester.pump();
    expect(
      tester
          .widget<LiquidGlassNavigationBar>(
            find.byType(LiquidGlassNavigationBar),
          )
          .currentIndex,
      4,
    );

    await tester.tap(find.text('Ana Sayfa').last);
    await tester.pump();
    await tester.tap(find.byTooltip('İlerlemeyi aç'));
    await tester.pump();
    expect(
      tester
          .widget<LiquidGlassNavigationBar>(
            find.byType(LiquidGlassNavigationBar),
          )
          .currentIndex,
      2,
    );
  });

  testWidgets('four tabs keep the separate add button available', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final fonts = FontLoader('Nunito')
        ..addFont(rootBundle.load('assets/fonts/Nunito-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Nunito-ExtraBold.ttf'));
      await fonts.load();
    });
    await pumpHome(tester, const MainShell(), width: 430);
    expect(
      find.descendant(
        of: find.byType(LiquidGlassNavigationBar),
        matching: find.byTooltip('Profil'),
      ),
      findsNothing,
    );

    for (final label in ['Ana Sayfa', 'Günlük', 'İlerleme', 'Tarifler']) {
      await tester.tap(find.byTooltip(label));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byTooltip('Yiyecek ekle'), findsOneWidget);
      await tester.tap(find.byTooltip('Yiyecek ekle'));
      await tester.pumpAndSettle();
      expect(find.text('Yiyecek arama ekranı'), findsOneWidget);
      Navigator.of(tester.element(find.text('Yiyecek arama ekranı'))).pop();
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('glass navigation fits narrow screens and large text', (
    tester,
  ) async {
    await pumpHome(
      tester,
      Scaffold(
        bottomNavigationBar: LiquidGlassNavigationBar(
          currentIndex: 0,
          onSelect: (_) {},
          onAddFood: () {},
        ),
      ),
      width: 320,
      dark: true,
      textScale: TextScaleOption.extraLarge.scale,
    );
    for (final label in [
      'Ana Sayfa',
      'Günlük',
      'İlerleme',
      'Tarifler',
      'Yiyecek ekle',
    ]) {
      expect(find.byTooltip(label), findsOneWidget);
    }
    final homeLabel = tester.getRect(find.text('Ana Sayfa'));
    final glass = tester.getRect(
      find.byKey(const ValueKey('navigation-glass-indicator')),
    );
    expect(homeLabel.left - glass.left, greaterThanOrEqualTo(6));
    expect(glass.right - homeLabel.right, greaterThanOrEqualTo(6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('navigation drag follows the finger and commits only on drop', (
    tester,
  ) async {
    var selected = 0;
    final selections = <int>[];
    await pumpHome(
      tester,
      StatefulBuilder(
        builder: (context, setScreenState) => Scaffold(
          bottomNavigationBar: LiquidGlassNavigationBar(
            currentIndex: selected,
            onSelect: (index) {
              selections.add(index);
              setScreenState(() => selected = index);
            },
            onAddFood: () {},
          ),
        ),
      ),
    );
    final progress = tester.getCenter(find.byTooltip('İlerleme'));
    final drag = await tester.startGesture(
      tester.getCenter(find.byTooltip('Ana Sayfa')),
    );
    await drag.moveBy(const Offset(24, 0));
    await tester.pump();
    await drag.moveTo(progress);
    await tester.pump();
    expect(selections, isEmpty);
    expect(
      tester
          .getCenter(find.byKey(const ValueKey('navigation-glass-indicator')))
          .dx,
      closeTo(progress.dx, 1),
    );
    await drag.up();
    await tester.pumpAndSettle();
    expect(selections, [2]);
    expect(selected, 2);

    final cancelled = await tester.startGesture(progress);
    await cancelled.moveBy(const Offset(24, 0));
    await cancelled.moveTo(tester.getCenter(find.byTooltip('Tarifler')));
    await tester.pump();
    await cancelled.cancel();
    await tester.pumpAndSettle();
    expect(selections, [2]);
    expect(selected, 2);

    await tester.tap(find.byTooltip('Günlük'));
    await tester.pumpAndSettle();
    expect(selected, 1);
    expect(tester.takeException(), isNull);
  });
}
