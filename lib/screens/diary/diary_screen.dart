import '../../widgets/glass_choice_bar.dart';
import '../../widgets/liquid_glass_dialog.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../data/food_measure.dart';
import '../../data/stats/daily_summary.dart';
import '../../router.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_notice.dart';
import '../../widgets/liquid_glass_date_picker.dart';
import '../../widgets/liquid_glass_surface.dart';
import '../../widgets/section_card.dart';

/// Ports project/Diary.dc.html (light), project/Diary-dark.dc.html (dark,
/// via the shared theme) and project/DiaryEmpty.dc.html.
///
/// Local state holds the selected day (a Monday-start week strip, plus a
/// native date picker behind the calendar button). Today's entries come
/// straight from [AppState.todayEntries]; any other day is read live from
/// the database via [AppState.watchEntriesForDate]. A past day with nothing
/// logged shows the empty state from DiaryEmpty.dc.html.
///
/// Per-meal calorie goals (breakfast/lunch/dinner/snack) aren't part of the
/// shared mock-data model, so a small local split of the overall
/// [UserProfile.calorieGoal] is used here purely for display, matching the
/// exact numbers shown in Diary.dc.html (460/650/550/190, summing to 1850).
class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key});

  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  late DateTime _selectedDate = _dateOnly(context.read<AppState>().clock());

  static const _dayWidth = 52.0;
  static const _dayGap = 8.0;
  final _dayScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _revealSelectedDay();
  }

  @override
  void dispose() {
    _dayScroll.dispose();
    super.dispose();
  }

  void _revealSelectedDay() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_dayScroll.hasClients) return;
      final position = _dayScroll.position;
      if (!position.hasContentDimensions) return;

      final inset = AppSpacing.pageInset(context);
      final start = inset + (_selectedDate.weekday - 1) * (_dayWidth + _dayGap);
      final end = start + _dayWidth;
      final visibleStart = position.pixels + inset;
      final visibleEnd = position.pixels + position.viewportDimension - inset;
      final double target;
      if (start < visibleStart) {
        target = start - inset;
      } else if (end > visibleEnd) {
        target = end + inset - position.viewportDimension;
      } else {
        return;
      }
      _dayScroll.jumpTo(
        target.clamp(position.minScrollExtent, position.maxScrollExtent),
      );
    });
  }

  static const _weekdayShort = [
    'Pzt',
    'Sal',
    'Çar',
    'Per',
    'Cum',
    'Cmt',
    'Paz',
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
  static const _mealTitles = {
    MealType.breakfast: 'Kahvaltı',
    MealType.lunch: 'Öğle yemeği',
    MealType.dinner: 'Akşam yemeği',
    MealType.snack: 'Ara öğün',
  };
  static const _mealGoals = {
    MealType.breakfast: 460,
    MealType.lunch: 650,
    MealType.dinner: 550,
    MealType.snack: 190,
  };

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Cached per selected day so rebuilds don't resubscribe (and re-query)
  /// on every frame.
  DateTime? _streamDay;
  Stream<List<FoodLogEntry>>? _dayStream;

  /// Rows swiped away but not yet gone from the data source; hidden right
  /// away so the [Dismissible] leaves the tree before the write finishes.
  final Set<String> _hiddenIds = {};

  final _expanded = <MealType>{};
  void _selectDay(DateTime date) {
    setState(() {
      if (!_isSameDay(_selectedDate, date)) _expanded.clear();
      _selectedDate = date;
    });
    _revealSelectedDay();
  }

  Future<void> _delete(FoodLogEntry entry) async {
    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _hiddenIds.add(entry.id));
    try {
      await state.deleteEntry(entry.id);
    } catch (_) {
      if (mounted) setState(() => _hiddenIds.remove(entry.id));
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          glassNotice(
            error: true,
            content: Text('Silinemedi, lütfen tekrar dene.'),
          ),
        );
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        glassNotice(
          content: Text('${entry.foodName} silindi'),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Geri al',
            onPressed: () => _restore(entry, state, messenger),
          ),
        ),
      );
  }

  Future<void> _restore(
    FoodLogEntry entry,
    AppState state,
    ScaffoldMessengerState messenger,
  ) async {
    try {
      await state.restoreEntry(entry.id);
    } catch (_) {
      messenger.showSnackBar(
        glassNotice(
          error: true,
          content: Text('Geri alınamadı, lütfen tekrar dene.'),
        ),
      );
      return;
    }
    if (mounted) setState(() => _hiddenIds.remove(entry.id));
  }

  Stream<List<FoodLogEntry>> _entriesFor(AppState state, DateTime day) {
    if (_streamDay != day || _dayStream == null) {
      _streamDay = day;
      _dayStream = state.watchEntriesForDate(day);
    }
    return _dayStream!;
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<DateTime> get _weekDays {
    final monday = _selectedDate.subtract(
      Duration(days: _selectedDate.weekday - 1),
    );
    return List.generate(7, (i) => monday.add(Duration(days: i)));
  }

  void _shiftWeek(int deltaDays) {
    _selectDay(_selectedDate.add(Duration(days: deltaDays)));
  }

  Future<void> _openCalendar() async {
    final now = context.read<AppState>().clock();
    final picked = await showLiquidGlassDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
    );
    if (picked != null && mounted) {
      _selectDay(_dateOnly(picked));
    }
  }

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
    final colors = context.dengeColors;
    final state = context.watch<AppState>();
    final isToday = _isSameDay(_selectedDate, state.clock());

    Widget dayContent(DailySummary summary) {
      // Today always shows the meal cards (with their "add" prompts); only
      // a past or future day with nothing logged falls back to the empty
      // illustration.
      if (!isToday && summary.isEmpty) return _buildEmpty(context);
      return _buildFilled(context, theme, colors, state, summary, isToday);
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 140),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(context),
              SizedBox(height: AppSpacing.sectionGap(context)),
              _buildWeekNav(context),
              const SizedBox(height: 8),
              _buildDayStrip(context),
              SizedBox(height: AppSpacing.sectionGap(context)),
              if (isToday)
                dayContent(
                  _hiddenIds.isEmpty
                      ? state.todaySummary
                      : DailySummary.fromEntries([
                          for (final e in state.todayEntries)
                            if (!_hiddenIds.contains(e.id)) e,
                        ]),
                )
              else
                StreamBuilder<List<FoodLogEntry>>(
                  key: ValueKey(_selectedDate),
                  stream: _entriesFor(state, _selectedDate),
                  builder: (context, snapshot) {
                    final entries = snapshot.data;
                    if (entries == null) {
                      return const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    return dayContent(
                      DailySummary.fromEntries([
                        for (final e in entries)
                          if (!_hiddenIds.contains(e.id)) e,
                      ]),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.pageInset(context),
        8,
        AppSpacing.pageInset(context),
        0,
      ),
      child: Row(
        children: [
          Expanded(child: Text('Günlük', style: theme.textTheme.headlineLarge)),
          Tooltip(
            message: 'Tarih seç',
            child: LiquidGlassSurface(
              pressScale: 0.96,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _openCalendar,
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Icon(
                    Icons.calendar_today_rounded,
                    size: 20,
                    color: theme.textTheme.bodyLarge?.color,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekNav(BuildContext context) {
    final theme = Theme.of(context);
    final label =
        '${_monthNames[_selectedDate.month - 1]} ${_selectedDate.year}';
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.pageInset(context)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          LiquidGlassSurface(
            child: IconButton(
              onPressed: () => _shiftWeek(-7),
              icon: const Icon(Icons.chevron_left_rounded),
              tooltip: 'Önceki hafta',
            ),
          ),
          Text(label, style: theme.textTheme.titleMedium),
          LiquidGlassSurface(
            child: IconButton(
              onPressed: () => _shiftWeek(7),
              icon: const Icon(Icons.chevron_right_rounded),
              tooltip: 'Sonraki hafta',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayStrip(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final today = _dateOnly(context.read<AppState>().clock());
    return SizedBox(
      height: 88,
      child: ListView.separated(
        controller: _dayScroll,
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.pageInset(context),
          vertical: 4,
        ),
        scrollDirection: Axis.horizontal,
        itemCount: 7,
        separatorBuilder: (_, __) => const SizedBox(width: _dayGap),
        itemBuilder: (context, i) {
          final day = _weekDays[i];
          final selected = _isSameDay(day, _selectedDate);
          final isToday = _isSameDay(day, today);
          return Semantics(
            key: selected ? const ValueKey('diary-selected-day') : null,
            selected: selected,
            child: LiquidGlassSurface(
              borderRadius: 16,
              showShadow: false,
              tint: selected ? Theme.of(context).colorScheme.primary : null,
              droplet: selected,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _selectDay(day),
                child: Container(
                  width: _dayWidth,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: MediaQuery.highContrastOf(context)
                          ? scheme.outline
                          : selected
                          ? scheme.primary.withValues(alpha: 0.22)
                          : Colors.transparent,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _weekdayShort[i],
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: selected
                              ? AppTheme.primaryText(theme.brightness)
                              : scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${day.day}',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: selected
                              ? AppTheme.primaryText(theme.brightness)
                              : scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selected
                              ? scheme.primary
                              : (isToday ? scheme.primary : Colors.transparent),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilled(
    BuildContext context,
    ThemeData theme,
    DengeColors colors,
    AppState state,
    DailySummary summary,
    bool isToday,
  ) {
    final goal = state.user.calorieGoal;
    final consumed = summary.kcal;
    final over = goal > 0 && consumed > goal;
    final remaining = goal <= 0 ? 0 : (goal - consumed).abs();
    final accent = theme.brightness == Brightness.dark
        ? const Color(0xFFFFB66C)
        : const Color(0xFFC4510C);
    final progress = goal == 0 ? 0.0 : (consumed / goal).clamp(0.0, 1.0);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.pageInset(context),
        0,
        AppSpacing.pageInset(context),
        0,
      ),
      child: Column(
        children: [
          SectionCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isToday
                          ? 'Bugün'
                          : '${_selectedDate.day} ${_monthNames[_selectedDate.month - 1]}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    RichText(
                      text: TextSpan(
                        style: theme.textTheme.bodyMedium,
                        children: [
                          TextSpan(
                            text: '${_thousands(consumed)} ',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: theme.textTheme.bodyLarge?.color,
                            ),
                          ),
                          TextSpan(text: '/ ${_thousands(goal)} kcal'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: TweenAnimationBuilder<Color?>(
                    tween: ColorTween(
                      end: over ? accent : AppTheme.ring(theme.brightness),
                    ),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 300),
                    builder: (context, color, _) => LinearProgressIndicator(
                      value: progress,
                      minHeight: 10,
                      backgroundColor: colors.trackBackground,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _macroDot(
                      colors.protein,
                      'P ${summary.proteinG.round()} g',
                      theme,
                    ),
                    _macroDot(
                      colors.carbs,
                      'K ${summary.carbsG.round()} g',
                      theme,
                    ),
                    _macroDot(colors.fat, 'Y ${summary.fatG.round()} g', theme),
                    Text(
                      over
                          ? '${_thousands(remaining)} kcal aşıldı'
                          : '$remaining kcal kaldı',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: over
                            ? accent
                            : AppTheme.primaryText(theme.brightness),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: AppSpacing.sectionGap(context)),
          for (final type in MealType.values) ...[
            _buildMealCard(context, theme, colors, summary.meal(type)),
            SizedBox(height: AppSpacing.sectionGap(context)),
          ],
        ],
      ),
    );
  }

  /// One logged food: swipe left to delete (with undo), tap to edit its
  /// serving or meal.
  Future<void> _transfer(FoodLogEntry entry) async {
    var copy = false;
    final destination = await showLiquidGlassBottomSheet<MealType>(
      context: context,
      builder: (sheet) => StatefulBuilder(
        builder: (context, refresh) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                entry.foodName,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                '${_mealTitles[entry.meal]} · ${servingText(entry.servingLabel, entry.amount)} · ${entry.kcal} kcal',
              ),
              const SizedBox(height: 16),
              GlassChoiceBar(
                labels: const ['Taşı', 'Kopyala'],
                index: copy ? 1 : 0,
                onChanged: (i) => refresh(() => copy = i == 1),
              ),
              const SizedBox(height: 8),
              for (final meal in _mealTitles.keys)
                if (meal != entry.meal)
                  ListTile(
                    leading: Icon(_mealIcons[meal]),
                    title: Text(_mealTitles[meal]!),
                    trailing: Icon(
                      copy ? Icons.copy_rounded : Icons.arrow_forward_rounded,
                    ),
                    onTap: () => Navigator.pop(sheet, meal),
                  ),
            ],
          ),
        ),
      ),
    );
    if (destination == null || !mounted) return;
    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    void failed() {
      if (messenger.mounted) {
        messenger.showSnackBar(
          glassNotice(error: true, content: const Text('Öğün güncellenemedi.')),
        );
      }
    }

    try {
      String? copyId;
      if (copy) {
        copyId = (await state.copyEntry(entry, destination)).id;
      } else {
        await state.updateEntry(entry.id, meal: destination, original: entry);
      }
      if (!messenger.mounted) return;
      messenger
        ..removeCurrentSnackBar()
        ..showSnackBar(
          glassNotice(
            content: Text(
              "${entry.foodName} ${copy ? 'kopyalandı' : 'taşındı'} · ${_mealTitles[destination]}",
            ),
            action: SnackBarAction(
              label: 'Geri al',
              onPressed: () async {
                try {
                  if (copyId != null) {
                    await state.deleteEntry(copyId);
                  } else {
                    await state.updateEntry(entry.id, meal: entry.meal);
                  }
                } catch (_) {
                  failed();
                }
              },
            ),
          ),
        );
    } catch (_) {
      failed();
    }
  }

  Widget _buildEntryRow(
    BuildContext context,
    ThemeData theme,
    FoodLogEntry entry,
  ) {
    final scheme = theme.colorScheme;
    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _delete(entry),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          Icons.delete_outline_rounded,
          color: scheme.onErrorContainer,
          semanticLabel: 'Sil',
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).push(AppRoutes.pushEditEntry(entry)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.foodName,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      servingText(entry.servingLabel, entry.amount),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${entry.kcal} kcal',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppTheme.primaryText(theme.brightness),
                ),
              ),
              IconButton(
                tooltip: 'Taşı veya kopyala',
                onPressed: () => _transfer(entry),
                icon: const Icon(Icons.more_horiz_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _macroDot(Color color, String label, ThemeData theme) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: theme.textTheme.bodyMedium?.color,
          ),
        ),
      ],
    );
  }

  Widget _buildMealCard(
    BuildContext context,
    ThemeData theme,
    DengeColors colors,
    MealSummary meal,
  ) {
    final type = meal.meal;
    final title = _mealTitles[type]!;
    final open = _expanded.contains(type);
    final groups = groupServings(meal.entries);
    final canAdd = !_selectedDate.isAfter(context.read<AppState>().clock());
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final goal = _mealGoals[type]!;
    final scheme = theme.colorScheme;

    return SectionCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  expanded: open,
                  button: true,
                  child: InkWell(
                    key: ValueKey('meal-${type.name}'),
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(() {
                      if (!_expanded.remove(type)) _expanded.add(type);
                    }),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: meal.entries.isEmpty
                                ? scheme.onSurface.withValues(alpha: 0.06)
                                : scheme.primary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: meal.entries.isEmpty
                                  ? scheme.onSurface.withValues(alpha: 0.12)
                                  : scheme.primary.withValues(alpha: 0.18),
                            ),
                          ),
                          child: Icon(
                            _mealIcons[type],
                            color: meal.entries.isEmpty
                                ? scheme.onSurfaceVariant
                                : AppTheme.primaryText(theme.brightness),
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(title, style: theme.textTheme.titleMedium),
                              RichText(
                                text: TextSpan(
                                  style: theme.textTheme.bodyMedium,
                                  children: [
                                    TextSpan(
                                      text: '${meal.kcal}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: theme.textTheme.bodyLarge?.color,
                                      ),
                                    ),
                                    TextSpan(text: ' / $goal kcal'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (groups.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.09),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              '${groups.length}',
                              semanticsLabel: '${groups.length} çeşit',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.primary,
                              ),
                            ),
                          ),

                        AnimatedRotation(
                          turns: open ? 0.5 : 0,
                          duration: duration,
                          child: Icon(
                            Icons.expand_more_rounded,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (canAdd)
                LiquidGlassSurface(
                  borderRadius: 100,
                  tint: scheme.primary,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.of(context).push(
                      AppRoutes.pushSearch(
                        initialMeal: type,
                        day: _selectedDate,
                      ),
                    ),
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: Icon(
                        Icons.add_rounded,
                        color: scheme.onPrimaryContainer,
                        size: 22,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          AnimatedSize(
            alignment: Alignment.topCenter,
            duration: duration,
            curve: Curves.easeOutCubic,
            child: !open
                ? const SizedBox(width: double.infinity)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (meal.entries.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.only(top: 4),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(color: colors.divider),
                            ),
                          ),
                          child: Column(
                            children: [
                              for (final group in groups)
                                if (group.items.length == 1)
                                  _buildEntryRow(context, theme, group.first)
                                else
                                  ExpansionTile(
                                    key: ValueKey(group.first.id),
                                    tilePadding: EdgeInsets.zero,
                                    shape: const Border(),
                                    title: Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          group.first.foodName,
                                          style: theme.textTheme.bodyLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        LiquidGlassSurface(
                                          showShadow: false,
                                          tint: scheme.primary,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 3,
                                            ),
                                            child: Text(
                                              metricQuantity(
                                                    group.first.servingLabel,
                                                    group.amount,
                                                  ) ??
                                                  '×${group.count}',
                                              style: theme.textTheme.labelLarge,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    subtitle: Text(
                                      [
                                        if (group.first.brand.isNotEmpty)
                                          group.first.brand,
                                        if (metricQuantity(
                                              group.first.servingLabel,
                                              group.amount,
                                            ) ==
                                            null)
                                          group.first.servingLabel,
                                      ].join(' · '),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '${group.kcal} kcal',
                                          style: theme.textTheme.labelLarge,
                                        ),
                                        const Icon(Icons.expand_more),
                                      ],
                                    ),
                                    children: [
                                      for (final entry in group.items)
                                        _buildEntryRow(context, theme, entry),
                                    ],
                                  ),
                            ],
                          ),
                        ),
                      ] else if (canAdd) ...[
                        const SizedBox(height: 16),
                        LiquidGlassSurface(
                          borderRadius: 18,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => Navigator.of(context).push(
                              AppRoutes.pushSearch(
                                initialMeal: type,
                                day: _selectedDate,
                              ),
                            ),
                            child: Container(
                              height: 64,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: scheme.onSurface.withValues(
                                    alpha: 0.12,
                                  ),
                                  width: 1,
                                  style: BorderStyle.solid,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add_rounded,
                                    size: 18,
                                    color: AppTheme.primaryText(
                                      theme.brightness,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '$title ekle',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.primaryText(
                                        theme.brightness,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ] else
                        const Padding(
                          padding: EdgeInsets.only(top: 12),
                          child: Text('Bu öğünde kayıt yok.'),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty(BuildContext context) {
    if (_selectedDate.isAfter(context.read<AppState>().clock())) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'Gelecek günlere öğün eklenemez.',
          textAlign: TextAlign.center,
        ),
      );
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 0),
      child: Column(
        children: [
          LiquidGlassSurface(
            borderRadius: 1000,
            child: SizedBox(
              width: 140,
              height: 140,
              child: Icon(
                Icons.restaurant_rounded,
                size: 56,
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Tabağın henüz boş',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            '${_selectedDate.day} ${_monthNames[_selectedDate.month - 1]} günü için öğün ekleyebilirsin.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: 16,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.of(
                context,
              ).push(AppRoutes.pushSearch(day: _selectedDate)),
              icon: const Icon(Icons.add_rounded),
              label: const Text('İlk öğününü ekle'),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _quickAddChip(
                context,
                Icons.free_breakfast_rounded,
                'Kahvaltı',
                MealType.breakfast,
              ),
              _quickAddChip(
                context,
                Icons.wb_sunny_rounded,
                'Öğle',
                MealType.lunch,
              ),
              _quickAddChip(
                context,
                Icons.nightlight_rounded,
                'Akşam',
                MealType.dinner,
              ),
              _quickAddChip(
                context,
                Icons.cookie_rounded,
                'Ara öğün',
                MealType.snack,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _quickAddChip(
    BuildContext context,
    IconData icon,
    String label,
    MealType type,
  ) {
    final theme = Theme.of(context);
    return LiquidGlassSurface(
      borderRadius: 14,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(
          context,
        ).push(AppRoutes.pushSearch(initialMeal: type, day: _selectedDate)),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.12),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: AppTheme.primaryText(theme.brightness),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
