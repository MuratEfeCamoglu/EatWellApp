import 'package:denge/data/app_state.dart';
import 'package:denge/data/mock_data.dart';
import 'package:denge/screens/diary/diary_screen.dart';
import 'package:denge/screens/food/food_detail_screen.dart';
import 'package:denge/screens/home/home_screen.dart';
import 'package:denge/screens/profile/profile_screen.dart';
import 'package:denge/screens/progress/progress_screen.dart';
import 'package:denge/screens/recipes/recipes_screen.dart';
import 'package:denge/screens/search/search_screen.dart';
import 'package:denge/screens/settings/settings_screen.dart';
import 'package:denge/theme/app_theme.dart';
import 'package:flutter/material.dart';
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

  /// Where every text and icon of the page is drawn, in tree order.
  Future<List<Rect>> layoutOf(
    WidgetTester tester,
    Widget screen,
    ThemeData theme,
  ) async {
    tester.view
      ..physicalSize = const Size(1080, 6000)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(key: UniqueKey(), theme: theme, home: screen),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final items = find.byWidgetPredicate((w) => w is Text || w is Icon);
    return [
      for (final item in items.evaluate())
        if (item.renderObject case final RenderBox box)
          box.localToGlobal(Offset.zero) & box.size,
    ];
  }

  final screens = <String, Widget Function()>{
    'home': () => const HomeScreen(),
    'diary': () => const DiaryScreen(),
    'progress': () => const ProgressScreen(),
    'recipes': () => const RecipesScreen(),
    'profile': () => const ProfileScreen(),
    'settings': () => const SettingsScreen(),
    'search': () => const SearchScreen(),
    'food detail': () => FoodDetailScreen(food: MockData.searchResults.first),
  };

  for (final MapEntry(key: name, value: build) in screens.entries) {
    testWidgets('$name keeps the same layout in light and dark mode', (
      tester,
    ) async {
      final dark = await layoutOf(tester, build(), AppTheme.dark());
      final light = await layoutOf(tester, build(), AppTheme.light());
      expect(dark, isNotEmpty);
      expect(light, dark);
    });
  }
}
