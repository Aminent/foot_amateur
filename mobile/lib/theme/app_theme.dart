import 'package:flutter/material.dart';
import 'package:flex_color_scheme/flex_color_scheme.dart';

class AppColors {
  // Primary Blues
  static const Color primaryBlue = Color(0xFF1a73e8);
  static const Color primaryBlueDark = Color(0xFF1557b0);
  static const Color primaryBlueLight = Color(0xFF4285f4);
  static const Color primaryBlueLighter = Color(0xFF669df6);

  // Secondary Greens
  static const Color secondaryGreen = Color(0xFF34a853);
  static const Color secondaryGreenLight = Color(0xFF5bb974);

  // Status Colors
  static const Color successGreen = Color(0xFF34a853);
  static const Color warningYellow = Color(0xFFfbbc04);
  static const Color errorRed = Color(0xFFea4335);
  static const Color errorRedLight = Color(0xFFef6c61);

  // Neutral Colors
  static const Color background = Color(0xFFf8f9fa);
  static const Color surfaceWhite = Color(0xFFffffff);
  static const Color textPrimary = Color(0xFF202124);
  static const Color textSecondary = Color(0xFF5f6368);
  static const Color borderGrey = Color(0xFFe8eaed);
  static const Color dividerGrey = Color(0xFFf1f3f4);
  static const Color fieldFill = Color(0xFFF1F3F4);
}
class AppTheme {
  static ThemeData buildTheme() {
    final baseTheme = FlexThemeData.light(
      useMaterial3: true,
      colors: const FlexSchemeColor(
        primary: AppColors.primaryBlue,
        primaryContainer: AppColors.primaryBlueLight,
        secondary: AppColors.secondaryGreen,
        secondaryContainer: AppColors.secondaryGreenLight,
        tertiary: AppColors.warningYellow,
        tertiaryContainer: AppColors.primaryBlueLighter,
        appBarColor: AppColors.primaryBlue,
        error: AppColors.errorRed,
      ),
      scaffoldBackground: AppColors.background,
      surfaceMode: FlexSurfaceMode.highScaffoldLowSurfaces,
      blendLevel: 8,
      appBarStyle: FlexAppBarStyle.primary,
      appBarOpacity: 1,
      subThemesData: const FlexSubThemesData(
        blendOnLevel: 8,
        blendOnColors: false,
        defaultRadius: 14,
      ),
      visualDensity: FlexColorScheme.comfortablePlatformDensity,
    );

    // Composants : coins plus arrondis, surfaces plates, champs remplis,
    // boutons plus hauts, feuilles et dialogues modernes.
    final radius = BorderRadius.circular(14);
    OutlineInputBorder ib(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: c, width: w),
        );
    final btnText = TextStyle(
        fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.2);
    const btnPad = EdgeInsets.symmetric(horizontal: 22, vertical: 14);
    const btnMin = Size(64, 50);

    return baseTheme.copyWith(
      scaffoldBackgroundColor: AppColors.background,

      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: AppColors.surfaceWhite,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: AppColors.surfaceWhite,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),

      cardTheme: CardThemeData(
        color: AppColors.surfaceWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.dividerGrey),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryBlue,
          foregroundColor: AppColors.surfaceWhite,
          disabledBackgroundColor: AppColors.borderGrey,
          elevation: 0,
          minimumSize: btnMin,
          padding: btnPad,
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: btnText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryBlue,
          foregroundColor: AppColors.surfaceWhite,
          minimumSize: btnMin,
          padding: btnPad,
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: btnText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          backgroundColor: AppColors.surfaceWhite,
          side: const BorderSide(color: AppColors.borderGrey, width: 1.2),
          minimumSize: btnMin,
          padding: btnPad,
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: btnText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primaryBlue,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: btnText,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: AppColors.surfaceWhite,
        elevation: 2,
        highlightElevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.fieldFill,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: ib(Colors.transparent),
        enabledBorder: ib(Colors.transparent),
        disabledBorder: ib(Colors.transparent),
        focusedBorder: ib(AppColors.primaryBlue, 1.6),
        errorBorder: ib(AppColors.errorRed),
        focusedErrorBorder: ib(AppColors.errorRed, 1.6),
        labelStyle: const TextStyle(color: AppColors.textSecondary),
        floatingLabelStyle: const TextStyle(
            color: AppColors.primaryBlue, fontWeight: FontWeight.w600),
        hintStyle: const TextStyle(color: AppColors.textSecondary),
        prefixIconColor: AppColors.textSecondary,
        suffixIconColor: AppColors.textSecondary,
      ),

      chipTheme: ChipThemeData(
        backgroundColor: AppColors.background,
        selectedColor: AppColors.primaryBlue.withOpacity(0.12),
        side: BorderSide.none,
        labelStyle: const TextStyle(
            color: AppColors.textPrimary, fontWeight: FontWeight.w500),
        secondaryLabelStyle: const TextStyle(
            color: AppColors.primaryBlue, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: const StadiumBorder(),
        checkmarkColor: AppColors.primaryBlue,
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surfaceWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surfaceWhite,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: AppColors.borderGrey,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.textPrimary,
        contentTextStyle: TextStyle(
            color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
        actionTextColor: AppColors.primaryBlueLighter,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surfaceWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),

      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        shape: RoundedRectangleBorder(borderRadius: radius),
        iconColor: AppColors.textSecondary,
        minVerticalPadding: 10,
      ),
      dividerTheme: const DividerThemeData(
          color: AppColors.dividerGrey, thickness: 1, space: 1),

      tabBarTheme: TabBarThemeData(
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
        labelStyle:
            TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        unselectedLabelStyle:
            TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        indicator: const UnderlineTabIndicator(
          borderRadius: BorderRadius.all(Radius.circular(3)),
          borderSide: BorderSide(width: 3, color: AppColors.primaryBlueLight),
        ),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? Colors.white
                : AppColors.textSecondary),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? AppColors.primaryBlue
                : AppColors.dividerGrey),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primaryBlue,
        linearTrackColor: AppColors.dividerGrey,
      ),

      // Text Themes
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
        displayMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
        headlineSmall: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: AppColors.textPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: AppColors.textPrimary,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
