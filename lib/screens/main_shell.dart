import 'package:flutter/material.dart';

import '../router.dart';
import '../widgets/liquid_glass_navigation.dart';
import 'diary/diary_screen.dart';
import 'home/home_screen.dart';
import 'profile/profile_screen.dart';
import 'progress/progress_screen.dart';
import 'recipes/recipes_screen.dart';

/// Keeps the four navigation screens and the existing profile shortcut alive.
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _index = widget.initialIndex;

  /// Tabs are built the first time they're opened (then kept alive), so
  /// startup doesn't pay for the recipe grid, charts, etc. up front.
  late final Set<int> _visited = {widget.initialIndex};

  void _selectTab(int index) => setState(() {
    _index = index;
    _visited.add(index);
  });

  @override
  Widget build(BuildContext context) {
    final tabs = [
      HomeScreen(
        onOpenDiary: () => _selectTab(1),
        onOpenProgress: () => _selectTab(2),
        onOpenProfile: () => _selectTab(4),
      ),
      const DiaryScreen(),
      const ProgressScreen(),
      const RecipesScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: _index,
        children: [
          for (var i = 0; i < tabs.length; i++)
            // Pause animations (e.g. the water wave) in hidden tabs.
            TickerMode(
              enabled: i == _index,
              child: _visited.contains(i) ? tabs[i] : const SizedBox.shrink(),
            ),
        ],
      ),
      bottomNavigationBar: LiquidGlassNavigationBar(
        currentIndex: _index,
        onSelect: _selectTab,
        onAddFood: () => Navigator.of(context).pushNamed(AppRoutes.search),
      ),
    );
  }
}
