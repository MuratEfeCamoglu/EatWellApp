import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../router.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/liquid_glass_surface.dart';
import 'water_tracker_card.dart';

/// Ports project/Home.dc.html (light) and project/Home-dark.dc.html (dark)
/// from the design canvas: greeting header with streak pill + avatar,
/// calorie ring card, macro bars, water tracker, weekly streak strip and
/// today's meals summary.
///
/// This screen is one of [MainShell]'s tabs, so the shell provides the
/// bottom navigation and floating action button. Its shortcuts use callbacks
/// from the shell to select the corresponding sibling tab.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.onOpenDiary,
    this.onOpenProgress,
    this.onOpenProfile,
  });

  final VoidCallback? onOpenDiary;
  final VoidCallback? onOpenProgress;
  final VoidCallback? onOpenProfile;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  static const _weekdayNames = [
    'Pazartesi',
    'Salı',
    'Çarşamba',
    'Perşembe',
    'Cuma',
    'Cumartesi',
    'Pazar',
  ];
  static const _monthNames = [
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
  ];

  static const _mealIcons = {
    MealType.breakfast: Icons.free_breakfast_rounded,
    MealType.lunch: Icons.wb_sunny_rounded,
    MealType.dinner: Icons.nightlight_rounded,
    MealType.snack: Icons.cookie_rounded,
  };

  static String _thousands(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.dengeColors;
    final compact = theme.brightness == Brightness.dark;
    final screenInset = AppSpacing.pageInset(context);
    final cardGap = AppSpacing.sectionGap(context);
    final cardPadding = EdgeInsets.all(compact ? 16 : 20);
    final state = context.watch<AppState>();
    final now = state.clock();
    final dateLabel =
        '${_weekdayNames[now.weekday - 1]}, ${now.day} ${_monthNames[now.month - 1]}';
    final firstName = state.user.name.isEmpty
        ? ''
        : state.user.name.split(' ').first;
    final salutation = switch (now.hour) {
      >= 5 && < 12 => 'Günaydın',
      >= 12 && < 18 => 'İyi günler',
      >= 18 && < 23 => 'İyi akşamlar',
      _ => 'İyi geceler',
    };
    final greeting = firstName.isEmpty ? salutation : '$salutation, $firstName';
    final reduceMotion =
        state.reduceMotion || MediaQuery.disableAnimationsOf(context);
    final glassDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 160);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 140),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(screenInset, 8, screenInset, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(dateLabel, style: theme.textTheme.bodySmall),
                          const SizedBox(height: 2),
                          Text(greeting, style: theme.textTheme.headlineLarge),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    LiquidGlassSurface(
                      duration: glassDuration,
                      pressScale: reduceMotion ? 1 : 0.96,
                      tint: compact ? colors.streak : null,
                      child: Tooltip(
                        message: 'İlerlemeyi aç',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: widget.onOpenProgress,
                          child: SizedBox(
                            height: 48,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: Semantics(
                                label: '${state.streakDays} günlük seri',
                                excludeSemantics: true,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.local_fire_department_rounded,
                                      size: 20,
                                      color: colors.streak,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${state.streakDays}',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: compact
                                            ? colors.streakOnContainer
                                            : scheme.onSurface,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    LiquidGlassSurface(
                      duration: glassDuration,
                      pressScale: reduceMotion ? 1 : 0.96,
                      tint: compact ? scheme.primary : null,
                      child: Tooltip(
                        message: 'Profil',
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: widget.onOpenProfile,
                          child: CircleAvatar(
                            radius: 24,
                            backgroundColor: compact
                                ? scheme.primary.withValues(alpha: 0.12)
                                : Colors.transparent,
                            child: compact && state.user.initials.trim().isEmpty
                                ? Icon(
                                    Icons.person_rounded,
                                    color: scheme.onPrimaryContainer,
                                  )
                                : Text(
                                    state.user.initials,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: scheme.onPrimaryContainer,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  screenInset,
                  compact ? 14 : 24,
                  screenInset,
                  0,
                ),
                child: Column(
                  children: [
                    LiquidGlassSurface(
                      duration: glassDuration,
                      borderRadius: 24,
                      child: Padding(
                        padding: cardPadding,
                        child: _buildCalorieCard(context, state, glassDuration),
                      ),
                    ),
                    SizedBox(height: cardGap),
                    WaterTrackerCard(padding: cardPadding),
                    SizedBox(height: cardGap),
                    LiquidGlassSurface(
                      duration: glassDuration,
                      borderRadius: 24,
                      child: Padding(
                        padding: cardPadding,
                        child: _buildStreakCard(context, state, glassDuration),
                      ),
                    ),
                    SizedBox(height: cardGap),
                    LiquidGlassSurface(
                      duration: glassDuration,
                      borderRadius: 24,
                      child: Padding(
                        padding: cardPadding,
                        child: _buildMealsCard(context, state, glassDuration),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCalorieCard(
    BuildContext context,
    AppState state,
    Duration glassDuration,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.dengeColors;
    final compact = theme.brightness == Brightness.dark;
    final ringSize = compact ? 180.0 : 208.0;
    final sectionGap = compact ? 12.0 : 20.0;
    final goal = state.user.calorieGoal;
    final consumed = state.caloriesConsumedToday;
    final over = goal > 0 && consumed > goal;
    final remaining = goal <= 0 ? 0 : (goal - consumed).abs();
    final accent = theme.brightness == Brightness.dark
        ? const Color(0xFFFFB66C)
        : const Color(0xFFC4510C);
    final progress = goal == 0 ? 0.0 : (consumed / goal).clamp(0.0, 1.0);
    final ringColor = over ? accent : AppTheme.ring(theme.brightness);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Bugünkü kaloriler',
                style: theme.textTheme.titleMedium,
              ),
            ),
            LiquidGlassSurface(
              duration: glassDuration,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Text(
                  'Hedef ${_thousands(goal)} kcal',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: sectionGap),
        Center(
          child: SizedBox(
            width: ringSize,
            height: ringSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: ringSize,
                  height: ringSize,
                  child: TweenAnimationBuilder<Color?>(
                    tween: ColorTween(end: ringColor),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 300),
                    builder: (context, color, _) => CircularProgressIndicator(
                      value: progress,
                      strokeWidth: compact ? 17 : 20,
                      strokeCap: StrokeCap.round,
                      backgroundColor: colors.trackBackground,
                      color: color,
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _thousands(consumed),
                      style: TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                        color: theme.textTheme.bodyLarge?.color,
                      ),
                    ),
                    Text(
                      '/ ${_thousands(goal)} kcal',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: compact ? 10 : 16),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            _legendDot(context, ringColor, 'Alınan', consumed),
            if (over)
              Text(
                '${_thousands(remaining)} kcal aşıldı',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w800,
                ),
              )
            else
              _legendDot(context, colors.trackBackground, 'Kalan', remaining),
          ],
        ),
        SizedBox(height: sectionGap),
        Divider(height: 1, color: colors.divider),
        SizedBox(height: sectionGap),
        Row(
          children: [
            Expanded(
              child: _MacroBar(
                label: 'Protein',
                color: colors.protein,
                consumed: state.proteinConsumedG.round(),
                goal: state.user.proteinGoalG,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _MacroBar(
                label: 'Karb.',
                color: colors.carbs,
                consumed: state.carbsConsumedG.round(),
                goal: state.user.carbsGoalG,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _MacroBar(
                label: 'Yağ',
                color: colors.fat,
                consumed: state.fatConsumedG.round(),
                goal: state.user.fatGoalG,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _legendDot(
    BuildContext context,
    Color dotColor,
    String label,
    int value,
  ) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text('$label ', style: theme.textTheme.bodyMedium),
        Text(
          _thousands(value),
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: theme.textTheme.bodyLarge?.color,
          ),
        ),
      ],
    );
  }

  Widget _buildStreakCard(
    BuildContext context,
    AppState state,
    Duration glassDuration,
  ) {
    final theme = Theme.of(context);
    final colors = context.dengeColors;
    const dayInitials = ['P', 'S', 'Ç', 'P', 'C', 'C', 'P'];
    final now = state.clock();
    final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            LiquidGlassSurface(
              duration: glassDuration,
              child: SizedBox.square(
                dimension: 48,
                child: Icon(
                  Icons.local_fire_department_rounded,
                  color: colors.streak,
                  size: 26,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${state.streakDays} günlük seri!',
                    style: theme.textTheme.titleMedium,
                  ),
                  Text(
                    state.hasFoodLogOn(state.clock())
                        ? 'Bugünü kaydettin, serin devam ediyor.'
                        : state.streakDays == 0
                        ? 'Bugün bir yemek kaydet, serini başlat.'
                        : 'Bugünü de kaydet, seriyi koru.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        LiquidGlassSurface(
          duration: glassDuration,
          borderRadius: 20,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Row(
              children: List.generate(7, (i) {
                final day = DateTime(monday.year, monday.month, monday.day + i);
                final logged = state.hasFoodLogOn(day);
                final isToday =
                    day.year == now.year &&
                    day.month == now.month &&
                    day.day == now.day;
                return Expanded(
                  child: Semantics(
                    label:
                        '${day.day} ${_monthNames[day.month - 1]}: '
                        '${logged
                            ? 'kayıt var'
                            : isToday
                            ? 'bugün, kayıt yok'
                            : 'kayıt yok'}',
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          dayInitials[i],
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: isToday
                                ? colors.streakOnContainer
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 28,
                          height: 28,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: isToday
                                ? Border.all(color: colors.streak, width: 1.5)
                                : null,
                          ),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: logged
                                  ? colors.streak
                                  : theme.colorScheme.onSurface.withValues(
                                      alpha: 0.10,
                                    ),
                              shape: BoxShape.circle,
                              border: logged
                                  ? null
                                  : Border.all(
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.18),
                                    ),
                            ),
                            child: logged
                                ? const Icon(
                                    Icons.check_rounded,
                                    color: Colors.white,
                                    size: 14,
                                  )
                                : isToday
                                ? Icon(
                                    Icons.local_fire_department_rounded,
                                    color: colors.streak,
                                    size: 14,
                                  )
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMealsCard(
    BuildContext context,
    AppState state,
    Duration glassDuration,
  ) {
    final theme = Theme.of(context);
    final colors = context.dengeColors;
    final scheme = theme.colorScheme;
    final meals = state.todaysMeals;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Bugünkü öğünler',
                style: theme.textTheme.titleMedium,
              ),
            ),
            LiquidGlassSurface(
              duration: glassDuration,
              pressScale: glassDuration == Duration.zero ? 1 : 0.96,
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: scheme.onPrimaryContainer,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: widget.onOpenDiary,
                child: const Text('Günlüğe git'),
              ),
            ),
          ],
        ),
        for (var i = 0; i < meals.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: i == 0
                  ? null
                  : Border(
                      top: BorderSide(
                        color: colors.divider.withValues(alpha: 0.55),
                        width: 0.7,
                      ),
                    ),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: meals[i].logged
                        ? scheme.primary.withValues(alpha: 0.10)
                        : scheme.onSurface.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: meals[i].logged
                          ? scheme.primary.withValues(alpha: 0.18)
                          : scheme.onSurface.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Icon(
                    _mealIcons[meals[i].type],
                    color: meals[i].logged
                        ? scheme.onPrimaryContainer
                        : scheme.onSurfaceVariant,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(meals[i].title, style: theme.textTheme.titleSmall),
                      Text(
                        meals[i].description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                if (meals[i].logged)
                  RichText(
                    text: TextSpan(
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: scheme.onPrimaryContainer,
                      ),
                      children: [
                        TextSpan(text: '${meals[i].calories}'),
                        TextSpan(
                          text: ' kcal',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  LiquidGlassSurface(
                    duration: glassDuration,
                    pressScale: glassDuration == Duration.zero ? 1 : 0.96,
                    child: SizedBox.square(
                      dimension: 48,
                      child: IconButton(
                        tooltip: '${meals[i].title} öğününe yiyecek ekle',
                        style: IconButton.styleFrom(
                          foregroundColor: scheme.onPrimaryContainer,
                        ),
                        onPressed: () => Navigator.of(context).push(
                          AppRoutes.pushSearch(initialMeal: meals[i].type),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 22),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MacroBar extends StatelessWidget {
  const _MacroBar({
    required this.label,
    required this.color,
    required this.consumed,
    required this.goal,
  });

  final String label;
  final Color color;
  final int consumed;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.dengeColors;
    final progress = goal == 0 ? 0.0 : (consumed / goal).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        RichText(
          text: TextSpan(
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: theme.textTheme.bodyLarge?.color,
            ),
            children: [
              TextSpan(text: '$consumed'),
              TextSpan(
                text: ' / $goal g',
                style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            backgroundColor: colors.trackBackground,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}
