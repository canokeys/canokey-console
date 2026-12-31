import 'package:canokey_console/helper/theme/app_fonts.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  // surfaceContainer is the navigation surface. primaryContainer marks selection.
  static final lightTheme = _build(
    const ColorScheme.light(
      surfaceContainerLowest: Color(0xfff8f9f7),
      surfaceContainerHigh: Color(0xffecefea),
      errorContainer: Color(0xfffdebe8),
      onErrorContainer: Color(0xff9e2e28),
      surface: Color(0xffffffff),
      surfaceContainer: Color(0xfff3f4f1),
      onSurface: Color(0xff1d2421),
      onSurfaceVariant: Color(0xff53605a),
      outlineVariant: Color(0xffe5e9e5),
      outline: Color(0xff748179),
      primary: Color(0xff00745d),
      onPrimary: Color(0xffffffff),
      primaryContainer: Color(0xffddf4eb),
      error: Color(0xffb73630),
      onError: Color(0xffffffff),
    ),
  );
  static final darkTheme = _build(
    const ColorScheme.dark(
      surfaceContainerLowest: Color(0xff151816),
      surfaceContainerHigh: Color(0xff2c342f),
      errorContainer: Color(0xff482522),
      onErrorContainer: Color(0xffffb7ae),
      surface: Color(0xff1d211f),
      surfaceContainer: Color(0xff232925),
      onSurface: Color(0xfff0f3ef),
      onSurfaceVariant: Color(0xffb6c1b9),
      outlineVariant: Color(0xff303832),
      outline: Color(0xff87978d),
      primary: Color(0xff54d3aa),
      onPrimary: Color(0xff073a2b),
      primaryContainer: Color(0xff1c4034),
      error: Color(0xffff9e97),
      onError: Color(0xff401010),
    ),
  );

  static ThemeData _build(ColorScheme palette) {
    final c = palette.copyWith(
      secondary: palette.primary,
      onSecondary: palette.onPrimary,
      secondaryContainer: palette.brightness == Brightness.light
          ? const Color(0xffe7f3ee)
          : palette.primaryContainer,
      onSecondaryContainer: palette.brightness == Brightness.light
          ? const Color(0xff12634f)
          : palette.link,
      onPrimaryContainer: palette.link,
      surfaceTint: Colors.transparent,
      surfaceContainerLow: palette.surface,
      surfaceContainerHighest: palette.surfaceContainer,
    );
    const shape = RoundedRectangleBorder(borderRadius: ConsoleStyle.control);
    final focus = WidgetStateProperty.resolveWith<BorderSide?>(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(color: c.primary, width: 2, strokeAlign: 3)
          : null,
    );
    final buttons = ButtonStyle(
      side: focus,
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return c.onSurface.withValues(alpha: .08);
        }
        if (states.contains(WidgetState.hovered)) {
          return c.onSurface.withValues(alpha: .04);
        }
        return null;
      }),
      visualDensity: VisualDensity.standard,
      minimumSize: const WidgetStatePropertyAll(Size(48, 40)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
      shape: const WidgetStatePropertyAll(shape),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(
          fontSize: 14,
          height: 20 / 14,
          fontWeight: FontWeight.w600,
          fontFamily: "IBM Plex Sans",
          fontFamilyFallback: cjkFontFallback,
        ),
      ),
      animationDuration: ConsoleStyle.feedback,
      elevation: const WidgetStatePropertyAll(0),
    );
    final border = OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(8)),
      borderSide: BorderSide(color: c.outline),
    );
    final primary = buttons.copyWith(
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return null;
        return states.contains(WidgetState.hovered) ? c.actionHover : c.primary;
      }),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) ? null : c.onPrimary,
      ),
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: c,
      fontFamily: 'IBM Plex Sans',
      fontFamilyFallback: cjkFontFallback,
      scaffoldBackgroundColor: c.canvas,
      canvasColor: c.surface,
      cardColor: c.surface,
      primaryColor: c.primary,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      hoverColor: c.onSurface.withValues(alpha: .04),
      highlightColor: c.onSurface.withValues(alpha: .08),
      splashFactory: NoSplash.splashFactory,
      focusColor: c.primary.withValues(alpha: .12),
      iconTheme: IconThemeData(color: c.onSurfaceVariant, size: 20),
      iconButtonTheme: IconButtonThemeData(
        style:
            IconButton.styleFrom(
              minimumSize: const Size.square(40),
              tapTargetSize: MaterialTapTargetSize.padded,
              iconSize: 18,
              shape: shape,
              visualDensity: VisualDensity.standard,
            ).copyWith(
              side: focus,
              overlayColor: buttons.overlayColor,
              animationDuration: ConsoleStyle.feedback,
            ),
      ),
      filledButtonTheme: FilledButtonThemeData(style: primary),
      elevatedButtonTheme: ElevatedButtonThemeData(style: primary),
      textButtonTheme: TextButtonThemeData(
        style: buttons.copyWith(
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled) ? null : c.link,
          ),
          padding: const WidgetStatePropertyAll(EdgeInsets.all(8)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: buttons.copyWith(
          side: WidgetStateProperty.resolveWith(
            (states) => focus.resolve(states) ?? BorderSide.none,
          ),
          backgroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) return c.surfaceContainer;
            return s.contains(WidgetState.hovered)
                ? c.secondaryHover
                : c.secondaryContainer;
          }),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled)
                ? c.muted
                : c.onSecondaryContainer,
          ),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.surface,
        foregroundColor: c.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dividerColor: c.outlineVariant,
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 12),
        horizontalTitleGap: 12,
        minTileHeight: 48,
        shape: shape,
      ),
      dividerTheme: DividerThemeData(
        color: c.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(color: c.surface, elevation: 0, shape: shape),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        elevation: 3,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: ConsoleStyle.dialog),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.surface,
        elevation: 3,
        shape: const RoundedRectangleBorder(borderRadius: ConsoleStyle.card),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(c.surface),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: ConsoleStyle.card),
          ),
          elevation: const WidgetStatePropertyAll(3),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        errorMaxLines: 6,
        errorBorder: border.copyWith(borderSide: BorderSide(color: c.error)),
        focusedErrorBorder: border.copyWith(
          borderSide: BorderSide(color: c.error, width: 2),
        ),
        floatingLabelBehavior: FloatingLabelBehavior.always,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: c.primary, width: 2),
        ),
        hintStyle: TextStyle(color: c.onSurfaceVariant, fontSize: 14),
      ),
    );
    TextStyle style(double size, double height, FontWeight weight) => TextStyle(
      fontSize: size,
      height: height / size,
      fontWeight: weight,
      letterSpacing: 0,
      color: c.onSurface,
      fontFamily: 'IBM Plex Sans',
      fontFamilyFallback: cjkFontFallback,
    );
    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        headlineSmall: style(23, 30, FontWeight.w600),
        headlineMedium: style(28, 36, FontWeight.w600),
        titleLarge: style(20, 28, FontWeight.w600),
        titleMedium: style(17, 24, FontWeight.w600),
        titleSmall: style(16, 22, FontWeight.w500),
        bodyLarge: style(15, 22, FontWeight.w400),
        bodyMedium: style(15, 22, FontWeight.w400),
        bodySmall: style(13, 18, FontWeight.w400).copyWith(color: c.muted),
        labelLarge: style(14, 20, FontWeight.w600),
        labelMedium: style(14, 20, FontWeight.w600),
      ),
    );
  }
}
