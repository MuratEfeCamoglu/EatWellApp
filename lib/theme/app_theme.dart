import 'package:flutter/material.dart';

import 'app_colors.dart';
import '../widgets/liquid_glass_surface.dart';

/// Shared radii used throughout Denge's cards, fields and buttons.
class AppRadius {
  static const card = 24.0;
  static const field = 18.0;
  static const button = 100.0;
  static const pill = 24.0;
  static const iconBoxSmall = 12.0;
  static const iconBoxMedium = 14.0;
}

/// Shared spacing scale (matches the 8px grid used across the design).
class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  /// Side margin of every page. The same in light and dark mode, so switching
  /// the theme only changes colors and never moves anything.
  static const pageInset = 14.0;

  /// Gap between the cards of a page, also shared by both modes.
  static const sectionGap = 10.0;
}

class AppTheme {
  AppTheme._();

  static const _lightPrimary = Color(0xFF1F7A48);
  static const _lightPrimaryText = Color(0xFF1D7445);
  static const _lightPrimaryContainer = Color(0xFFE4F3EA);
  static const _lightBackground = Color(0xFFF5F8F4);
  static const _lightSurface = Color(0xFFFFFFFF);
  static const _lightTextPrimary = Color(0xFF14201A);
  static const _lightTextSecondary = Color(0xFF55655B);
  static const _lightRing = Color(0xFF35A866);

  static const _darkPrimary = Color(0xFF52D68A);
  static const _darkPrimaryText = Color(0xFF83DFA9);
  static const _scannerPrimaryContainer = Color(0xFF173726);
  static const _scannerBackground = Color(0xFF0D1410);
  static const _scannerSurface = Color(0xFF161F1A);
  static const _scannerTextPrimary = Color(0xFFECF3EE);
  static const _scannerTextSecondary = Color(0xFFA3B3A9);

  static Color ring(Brightness b) =>
      b == Brightness.dark ? _darkPrimary : _lightRing;

  static Color primaryText(Brightness b) =>
      b == Brightness.dark ? _darkPrimaryText : _lightPrimaryText;

  static const _fontFamily = 'Nunito';

  static TextTheme _textTheme(Color primary, Color secondary) {
    final base = Typography.material2021().black;
    return base
        .copyWith(
          displayLarge: base.displayLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -1,
            color: primary,
          ),
          headlineLarge: base.headlineLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: primary,
          ),
          headlineMedium: base.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: primary,
          ),
          titleLarge: base.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: primary,
          ),
          titleMedium: base.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: primary,
          ),
          titleSmall: base.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: primary,
          ),
          bodyLarge: base.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: primary,
          ),
          bodyMedium: base.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: secondary,
          ),
          bodySmall: base.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: secondary,
          ),
          labelLarge: base.labelLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: primary,
          ),
        )
        .apply(fontFamily: _fontFamily);
  }

  // Built themes are cached: constructing a ThemeData is costly, and a fresh
  // (non-identical) instance would force every Theme.of() dependent in the
  // app to rebuild.
  static final _lightCache = <bool, ThemeData>{};
  static final _darkCache = <bool, ThemeData>{};
  static final _scannerCache = <bool, ThemeData>{};

  static ThemeData light({bool reduceMotion = false}) =>
      _lightCache.putIfAbsent(reduceMotion, () => _buildLight(reduceMotion));

  static ThemeData dark({bool reduceMotion = false}) =>
      _darkCache.putIfAbsent(reduceMotion, () => _buildDark(reduceMotion));

  // Maintain a dark camera overlay when the app is in light mode.
  static ThemeData scanner({bool reduceMotion = false}) => _scannerCache
      .putIfAbsent(reduceMotion, () => _buildScanner(reduceMotion));

  static ThemeData _buildDark(bool reduceMotion) {
    const background = Color(0xFF0C0C0E);
    const text = Color(0xFFF5F5F7);
    const secondaryText = Color(0xFFABABB2);
    const scheme = ColorScheme.dark(
      primary: _darkPrimary,
      onPrimary: Color(0xFF081910),
      primaryContainer: Color(0xFF20362B),
      onPrimaryContainer: _darkPrimaryText,
      surface: Color(0xFF242428),
      surfaceContainerLowest: background,
      onSurface: text,
      onSurfaceVariant: secondaryText,
      outline: Color(0xFF777780),
      outlineVariant: Color(0xFF35353B),
      error: Color(0xFFFFB4AB),
      onError: Color(0xFF690005),
    );
    return _build(
      scheme,
      background,
      text,
      secondaryText,
      DengeColors.dark.copyWith(
        divider: const Color(0xFF414147),
        trackBackground: const Color(0xFF35353C),
        darkGlassRimOpacity: 0.16,
      ),
      reduceMotion,
    );
  }

  static ThemeData _buildLight(bool reduceMotion) {
    const scheme = ColorScheme.light(
      brightness: Brightness.light,
      primary: _lightPrimary,
      onPrimary: Colors.white,
      primaryContainer: _lightPrimaryContainer,
      onPrimaryContainer: _lightPrimaryText,
      surface: _lightSurface,
      onSurface: _lightTextPrimary,
      surfaceContainerLowest: _lightBackground,
      error: Color(0xFFB3261E),
      onError: Colors.white,
      outline: Color(0xFFE1E9E3),
    );
    return _build(
      scheme,
      _lightBackground,
      _lightTextPrimary,
      _lightTextSecondary,
      DengeColors.light,
      reduceMotion,
    );
  }

  static ThemeData _buildScanner(bool reduceMotion) {
    const scheme = ColorScheme.dark(
      brightness: Brightness.dark,
      primary: Color(0xFF4CC27F),
      onPrimary: Color(0xFF06170F),
      primaryContainer: _scannerPrimaryContainer,
      onPrimaryContainer: Color(0xFF6FD49B),
      surface: _scannerSurface,
      onSurface: _scannerTextPrimary,
      surfaceContainerLowest: _scannerBackground,
      error: Color(0xFFFFB4AB),
      onError: Color(0xFF690005),
      outline: Color(0xFF27342C),
    );
    return _build(
      scheme,
      _scannerBackground,
      _scannerTextPrimary,
      _scannerTextSecondary,
      DengeColors.dark,
      reduceMotion,
    );
  }

  static ThemeData _build(
    ColorScheme scheme,
    Color background,
    Color textPrimary,
    Color textSecondary,
    DengeColors dengeColors,
    bool reduceMotion,
  ) {
    final textTheme = _textTheme(textPrimary, textSecondary);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      fontFamily: _fontFamily,
      textTheme: textTheme,
      extensions: [dengeColors],
      pageTransitionsTheme: reduceMotion
          ? const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: _InstantPageTransitionsBuilder(),
                TargetPlatform.iOS: _InstantPageTransitionsBuilder(),
              },
            )
          : null,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: textPrimary,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(
        color: dengeColors.divider.withValues(alpha: 0.55),
        thickness: 0.7,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.transparent,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(
            color: scheme.onSurface.withValues(alpha: 0.12),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(
            color: scheme.onSurface.withValues(alpha: 0.12),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        hintStyle: TextStyle(color: textSecondary),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size.fromHeight(56),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
          elevation: 0,
        ).copyWith(backgroundBuilder: _filledButtonLayer),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style:
            OutlinedButton.styleFrom(
              foregroundColor: textPrimary,
              minimumSize: const Size.fromHeight(56),
              textStyle: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
              side: BorderSide.none,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.button),
              ),
            ).copyWith(
              backgroundBuilder: (context, states, child) => LiquidGlassSurface(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                child: child ?? const SizedBox.shrink(),
              ),
            ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryText(scheme.brightness),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.transparent,
        selectedColor: scheme.primary.withValues(alpha: 0.08),
        secondarySelectedColor: scheme.primary.withValues(alpha: 0.08),
        disabledColor: scheme.onSurface.withValues(alpha: 0.04),
        checkmarkColor: primaryText(scheme.brightness),
        labelStyle: textTheme.labelLarge?.copyWith(color: scheme.onSurface),
        secondaryLabelStyle: textTheme.labelLarge?.copyWith(
          color: primaryText(scheme.brightness),
        ),
        shape: const StadiumBorder(),
        side: BorderSide.none,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface.withValues(alpha: 0.96),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(
            color: scheme.brightness == Brightness.dark
                ? Colors.white.withValues(alpha: 0.32)
                : Colors.white.withValues(alpha: 0.72),
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface.withValues(alpha: 0.96),
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: scheme.surface,
        selectedItemColor: primaryText(scheme.brightness),
        unselectedItemColor: textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : Colors.white,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary.withValues(alpha: 0.5)
              : dengeColors.divider,
        ),
      ),
    );
  }

  // Filled actions retain their green contrast while sharing the glass rim.
  static Widget _filledButtonLayer(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child,
  ) {
    if (MediaQuery.highContrastOf(context)) {
      return child ?? const SizedBox.shrink();
    }
    final disabled = states.contains(WidgetState.disabled);
    final button = context.widget;
    final shape =
        (button is ButtonStyleButton
            ? button.style?.shape?.resolve(states)
            : null) ??
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        );
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape.copyWith(
          side: BorderSide(
            color: Colors.white.withValues(alpha: disabled ? 0.12 : 0.42),
          ),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: disabled ? 0.04 : 0.06),
            Colors.white.withValues(alpha: 0.02),
          ],
        ),
      ),
      child: child,
    );
  }
}

/// Used for the "Azaltılmış hareket" (reduce motion) accessibility setting:
/// swaps a page in immediately instead of animating it in.
class _InstantPageTransitionsBuilder extends PageTransitionsBuilder {
  const _InstantPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}
