import 'package:material_ui/material_ui.dart';

/// C1「歩くふたり」。配色の役割は docs/DESIGN.md を参照。
abstract final class AppTheme {
  /// pubspec.yaml の fonts に入れた Noto Sans JP (太さを変えられる版)。
  /// Flutter は fontWeight をそのまま太さの軸 (wght) に当てるので、太さは普段どおり指定すればよい。
  static const fontFamily = 'NotoSansJP';

  /// 日本語の文字は入っていないので、数字と「.」「/」「:」だけに使う ([numerals])。
  static const numeralFamily = 'BarlowCondensed';

  static const petrol = Color(0xFF173E48);
  static const mint = Color(0xFF9DE0CE);
  static const pink = Color(0xFFF6AEC5);

  static final ColorScheme lightScheme = ColorScheme.fromSeed(seedColor: petrol)
      .copyWith(
        primary: petrol,
        onPrimary: const Color(0xFFFFFFFF),
        primaryContainer: const Color(0xFFDDF3EB),
        onPrimaryContainer: petrol,
        secondaryContainer: mint,
        onSecondaryContainer: petrol,
        tertiary: const Color(0xFF9E3F67),
        tertiaryContainer: const Color(0xFFFBE7EF),
        onTertiaryContainer: petrol,
        onTertiary: const Color(0xFFFFFFFF),
        surface: const Color(0xFFFCF9F4),
        onSurface: petrol,
        onSurfaceVariant: const Color(0xFF536C66),
        surfaceContainerLowest: const Color(0xFFFFFFFF),
        surfaceContainerLow: const Color(0xFFFFFDFA),
        surfaceContainer: const Color(0xFFFFFDFA),
        surfaceContainerHigh: const Color(0xFFE9F1EC),
        surfaceContainerHighest: const Color(0xFFD9E7E1),
        outline: const Color(0xFF6C827A),
        outlineVariant: const Color(0xFFD1DED7),
        error: const Color(0xFFAC3526),
        onError: const Color(0xFFFFFFFF),
        errorContainer: const Color(0xFFFCE4DF),
        onErrorContainer: const Color(0xFF490E06),
      );

  static final ColorScheme darkScheme =
      ColorScheme.fromSeed(
        seedColor: petrol,
        brightness: Brightness.dark,
      ).copyWith(
        primary: mint,
        onPrimary: petrol,
        primaryContainer: const Color(0xFF25463F),
        onPrimaryContainer: const Color(0xFFE7F1EC),
        secondaryContainer: mint,
        onSecondaryContainer: petrol,
        tertiary: pink,
        tertiaryContainer: const Color(0xFF49303E),
        onTertiaryContainer: const Color(0xFFE7F1EC),
        onTertiary: const Color(0xFF48112D),
        surface: const Color(0xFF101F24),
        onSurface: const Color(0xFFE7F1EC),
        onSurfaceVariant: const Color(0xFFADC2BA),
        surfaceContainerLowest: const Color(0xFF0D191E),
        surfaceContainerLow: const Color(0xFF192D32),
        surfaceContainer: const Color(0xFF192D32),
        surfaceContainerHigh: const Color(0xFF213B40),
        surfaceContainerHighest: const Color(0xFF29474B),
        outline: const Color(0xFF7B978E),
        outlineVariant: const Color(0xFF35504A),
        error: const Color(0xFFFFB49F),
        onError: const Color(0xFF5A180F),
        errorContainer: const Color(0xFF762113),
        onErrorContainer: const Color(0xFFFFDBD3),
      );

  static ThemeData get light => _build(lightScheme);
  static ThemeData get dark => _build(darkScheme);

  static const radius = 14.0;
  static const sheetRadius = 22.0;

  /// 数字の文字。日付 (12.6)・あと何日 (10)・日数などに使う。
  /// [size] は Noto Sans JP の文字と並べたとき同じくらいに見えるよう、少し大きめに指定する。
  static TextStyle numerals(
    double size, {
    Color? color,
    FontWeight weight = FontWeight.w600,
    double height = 1.1,
  }) => TextStyle(
    fontFamily: numeralFamily,
    fontSize: size,
    fontWeight: weight,
    height: height,
    color: color,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// 文字の大きさと太さ。見出しは太く(700)、本文はふつう(400)にして、差をはっきりさせる。
  /// 日本語の本文は行の間を少し広げる。
  static TextTheme _text(TextTheme base) => base.copyWith(
    displayLarge: base.displayLarge?.copyWith(fontWeight: FontWeight.w700),
    headlineLarge: base.headlineLarge?.copyWith(fontWeight: FontWeight.w700),
    headlineMedium: base.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
    headlineSmall: base.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
    titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    titleSmall: base.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    bodyLarge: base.bodyLarge?.copyWith(height: 1.6),
    bodyMedium: base.bodyMedium?.copyWith(height: 1.6),
    labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w700),
  );

  static OutlineInputBorder _field(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: color, width: width),
      );

  static const _buttonShape = WidgetStatePropertyAll(StadiumBorder());
  static ThemeData _build(ColorScheme scheme) {
    final base = ThemeData(colorScheme: scheme, fontFamily: fontFamily);
    return base.copyWith(
      textTheme: _text(base.textTheme),
      // 一覧の行: 名前は少し太く、補足は細く薄く
      listTileTheme: ListTileThemeData(
        titleTextStyle: base.textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w500,
          color: scheme.onSurface,
        ),
        subtitleTextStyle: base.textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: scheme.secondaryContainer,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
        height: 72,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => base.textTheme.labelMedium?.copyWith(
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w400,
            color: states.contains(WidgetState.selected)
                ? scheme.onSurface
                : scheme.onSurfaceVariant,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? scheme.onSecondaryContainer
                : scheme.onSurfaceVariant,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        // ラベルは入力の前から欄の上に出す (中に出すと、入力した値や「任意」の欄の空の文字と見分けにくい)
        floatingLabelBehavior: FloatingLabelBehavior.always,
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        border: _field(scheme.outlineVariant),
        enabledBorder: _field(scheme.outline),
        focusedBorder: _field(scheme.primary, 2),
        errorBorder: _field(scheme.error),
        focusedErrorBorder: _field(scheme.error, 2),
        disabledBorder: _field(scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        margin: const EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: const StadiumBorder(),
          backgroundColor: scheme.secondaryContainer,
          foregroundColor: scheme.onSecondaryContainer,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          shape: _buttonShape,
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? scheme.outlineVariant
                  : scheme.onSurface,
              width: 1.5,
            ),
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? scheme.onSurface.withValues(alpha: 0.38)
                : scheme.onSurface,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: const ButtonStyle(shape: _buttonShape),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: const ButtonStyle(shape: _buttonShape),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.selected)
                ? scheme.secondaryContainer
                : scheme.outlineVariant,
          ),
        ),
        color: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.secondaryContainer
              : scheme.surfaceContainerLow,
        ),
        checkmarkColor: scheme.onSecondaryContainer,
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? scheme.onSurface.withValues(alpha: 0.38)
                : states.contains(WidgetState.selected)
                ? scheme.onSecondaryContainer
                : scheme.onSurface,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: _buttonShape,
          side: WidgetStatePropertyAll(BorderSide(color: scheme.outline)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.secondaryContainer
                : scheme.surfaceContainerLow,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.onSecondaryContainer
                : scheme.onSurface,
          ),
          textStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontFamily: fontFamily,
              fontSize: 14,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
            ),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(sheetRadius),
        ),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          height: 1.4,
          color: scheme.onSurface,
        ),
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          height: 1.6,
          color: scheme.onSurfaceVariant,
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(sheetRadius),
          ),
        ),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: petrol,
        foregroundColor: Colors.white,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 20,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.secondaryContainer,
        foregroundColor: scheme.onSecondaryContainer,
        elevation: 2,
        highlightElevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
        extendedTextStyle: const TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
