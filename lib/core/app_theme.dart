import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'theme/app_custom_theme.dart';

class AppTheme {
  /// Edge-to-Edge overlay style for dark royal screens (Android 15+ compliant).
  /// Leaves `statusBarColor` & `systemNavigationBarColor` unset so Flutter's
  /// PlatformPlugin does not invoke deprecated Window color setters on API 35+.
  static const SystemUiOverlayStyle royalOverlayStyle = SystemUiOverlayStyle(
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarIconBrightness: Brightness.light,
    systemNavigationBarContrastEnforced: false,
  );

  /// Edge-to-Edge overlay style for light-surface screens (dark icons).
  static const SystemUiOverlayStyle lightSurfaceOverlayStyle = SystemUiOverlayStyle(
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );
  // Imperial Gold & Purple color palette
  static const Color primaryColor = Color(0xFF2D1B4E); // Royal Purple
  static const Color primaryLight = Color(0xFF4A3070); // Light Purple
  static const Color primaryDark = Color(0xFF1A0F2E); // Deep Purple
  
  // Gold colors
  static const Color accentColor = Color(0xFFD4AF37); // Imperial Gold
  static const Color accentLight = Color(0xFFF5D76E); // Light Gold
  static const Color accentDark = Color(0xFFB8960C); // Dark Gold
  
  // Background colors
  static const Color backgroundColor = Color(0xFF1A0F2E); // Deep Purple
  static const Color surfaceColor = Color(0xFF2D1B4E); // Royal Purple
  static const Color cardColor = Color(0xFFFFFBF0); // Warm White
  
  // Functional colors
  static const Color errorColor = Color(0xFFD32F2F);
  static const Color successColor = Color(0xFF2E7D32);
  
  // Text colors
  static const Color textPrimary = Color(0xFF1A1A1A);
  static const Color textSecondary = Color(0xFF5A5A5A);
  static const Color textLight = Color(0xFFFFFFFF);
  static const Color textGold = Color(0xFFD4AF37);
  
  // Additional colors
  static const Color lockedColor = Color(0xFF6B5B7A);
  static const Color unlockedColor = Color(0xFFD4AF37);

  // Imperial Gradients
  static const LinearGradient imperialGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFF1A0F2E),
      Color(0xFF2D1B4E),
      Color(0xFF1A0F2E),
      Color(0xFF0D0618),
    ],
    stops: [0.0, 0.4, 0.7, 1.0],
  );

  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFB8960C),
      Color(0xFFD4AF37),
      Color(0xFFF5D76E),
      Color(0xFFD4AF37),
    ],
    stops: [0.0, 0.3, 0.7, 1.0],
  );

  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFFFFBF0),
      Color(0xFFFFFFFF),
      Color(0xFFFFFBF0),
    ],
  );

  // Text Styles
  static const String fontFamily = 'Cairo';

  static const TextStyle headingLarge = TextStyle(
    fontSize: 32,
    color: textLight,
    fontWeight: FontWeight.bold,
    fontFamily: 'Cairo', // Titles in Amiri
  );

  static const TextStyle headingMedium = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.bold,
    color: textLight,
    fontFamily: 'Cairo',
  );

  static const TextStyle headingSmall = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: textLight,
    fontFamily: 'Cairo',
  );

  static const TextStyle bodyLarge = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.normal,
    color: textLight,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.normal,
    color: textLight,
  );

  static const TextStyle buttonText = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    color: primaryDark,
  );

  // Box Decorations
  static BoxDecoration cardDecoration = BoxDecoration(
    gradient: cardGradient,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: accentColor.withAlpha(80), width: 1.5),
    boxShadow: [
      BoxShadow(
        color: accentColor.withAlpha(40),
        blurRadius: 20,
        offset: const Offset(0, 8),
      ),
    ],
  );

  static BoxDecoration gradientCardDecoration = BoxDecoration(
    gradient: goldGradient,
    borderRadius: BorderRadius.circular(20),
    boxShadow: [
      BoxShadow(
        color: accentColor.withAlpha(100),
        blurRadius: 20,
        offset: const Offset(0, 8),
      ),
    ],
  );

  // ThemeData
  static ThemeData get lightTheme => getThemeFor(AppCustomTheme.andalusianGold);

  static ThemeData getThemeFor(AppCustomTheme customTheme) {
    return ThemeData(
      extensions: <ThemeExtension<dynamic>>[customTheme],
      primaryColor: customTheme.surfaceCard,
      scaffoldBackgroundColor: customTheme.deepBackground,
      fontFamily: 'Cairo',
      colorScheme: ColorScheme.fromSeed(
        seedColor: customTheme.surfaceCard,
        primary: customTheme.surfaceCard,
        secondary: customTheme.sovereignAccent,
        surface: customTheme.surfaceCard,
        error: errorColor,
        brightness: Brightness.dark,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: textLight,
        elevation: 0,
        centerTitle: true,
        systemOverlayStyle: royalOverlayStyle,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: customTheme.sovereignAccent,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: customTheme.sovereignAccent,
          foregroundColor: customTheme.onAccent,
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: buttonText.copyWith(color: customTheme.onAccent),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: customTheme.sovereignAccent,
          side: BorderSide(color: customTheme.borderAccent, width: 2),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: customTheme.sovereignAccent,
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: customTheme.surfaceCard,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: customTheme.borderSubtle),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: customTheme.surfaceCard,
        contentTextStyle: TextStyle(
          fontFamily: 'Cairo',
          color: customTheme.textLight,
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
        ),
        actionTextColor: customTheme.sovereignAccent,
        behavior: SnackBarBehavior.floating,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: customTheme.borderAccent, width: 1.2),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: customTheme.surfaceCard,
        surfaceTintColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.85),
        elevation: 16,
        titleTextStyle: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: customTheme.sovereignAccent,
        ),
        contentTextStyle: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 14,
          color: customTheme.textLight,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: customTheme.borderAccent, width: 1.2),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: customTheme.surfaceCard,
        modalBackgroundColor: customTheme.surfaceCard,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: Colors.black.withValues(alpha: 0.85),
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        indicatorColor: customTheme.sovereignAccent,
        labelColor: customTheme.sovereignAccent,
        unselectedLabelColor: customTheme.textMuted,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? customTheme.sovereignAccent
              : customTheme.textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? customTheme.sovereignAccent.withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.14);
        }),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: customTheme.sovereignAccent,
        thumbColor: customTheme.sovereignAccent,
        inactiveTrackColor: Colors.white.withValues(alpha: 0.2),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: customTheme.deepBackground.withValues(alpha: 0.55),
        labelStyle: TextStyle(
          fontFamily: 'Cairo',
          color: customTheme.textMuted,
        ),
        hintStyle: TextStyle(
          fontFamily: 'Cairo',
          color: customTheme.textMuted.withValues(alpha: 0.7),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: customTheme.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: customTheme.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: customTheme.sovereignAccent, width: 1.6),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: customTheme.borderSubtle,
        thickness: 1,
      ),
      textTheme: const TextTheme(
        headlineLarge: headingLarge,
        headlineMedium: headingMedium,
        headlineSmall: headingSmall,
        bodyLarge: bodyLarge,
        bodyMedium: bodyMedium,
      ),
      iconTheme: IconThemeData(
        color: customTheme.sovereignAccent,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: customTheme.sovereignAccent,
      ),
    );
  }
}
