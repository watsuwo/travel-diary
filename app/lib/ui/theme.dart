import 'package:material_ui/material_ui.dart';

/// 色とフォント。ほぼ日を手がかりに、生成りの紙・真っ黒でない文字・テラコッタを少し・
/// ゴシック (Noto Sans JP) 1 本にする。決めた理由と値の一覧は docs/DESIGN.md の「色」「フォント」。
///
/// [ColorScheme.fromSeed] だけだと、指定した色が自動で別の色にずれるので、
/// 画面に出る色は下で上書きして、指定どおりの値にする。
abstract final class AppTheme {
  /// pubspec.yaml の fonts に入れた Noto Sans JP (太さを変えられる版)。
  /// Flutter は fontWeight をそのまま太さの軸 (wght) に当てるので、太さは普段どおり指定すればよい。
  static const fontFamily = 'NotoSansJP';

  /// メインの色 (テラコッタ)。
  static const terracotta = Color(0xFFB5553E);

  static final ColorScheme lightScheme =
      ColorScheme.fromSeed(seedColor: terracotta).copyWith(
        primary: terracotta,
        onPrimary: const Color(0xFFFFFFFF),
        secondaryContainer: const Color(0xFFF7E6D2),
        onSecondaryContainer: const Color(0xFF4D2A12),
        // 差し色 (からし)。記念日の点に使う
        tertiary: const Color(0xFFD9A441),
        onTertiary: const Color(0xFF3A2A00),
        // 背景は生成り、カードは白
        surface: const Color(0xFFFBF8F1),
        onSurface: const Color(0xFF3A302A),
        onSurfaceVariant: const Color(0xFF7A6C62),
        surfaceContainerLowest: const Color(0xFFFFFFFF),
        surfaceContainerLow: const Color(0xFFFFFFFF),
        surfaceContainer: const Color(0xFFF7F1E7),
        surfaceContainerHigh: const Color(0xFFF2EADF),
        surfaceContainerHighest: const Color(0xFFECE3D6),
        outlineVariant: const Color(0xFFEADFD2),
      );

  static final ColorScheme darkScheme =
      ColorScheme.fromSeed(
        seedColor: terracotta,
        brightness: Brightness.dark,
      ).copyWith(
        primary: const Color(0xFFE58B72),
        onPrimary: const Color(0xFF3A1408),
        secondaryContainer: const Color(0xFF4A3324),
        onSecondaryContainer: const Color(0xFFF7E0C8),
        tertiary: const Color(0xFFE5B85C),
        onTertiary: const Color(0xFF3A2A00),
        surface: const Color(0xFF211C18),
        onSurface: const Color(0xFFF1E7DD),
        onSurfaceVariant: const Color(0xFFB3A497),
        surfaceContainerLowest: const Color(0xFF1A1613),
        surfaceContainerLow: const Color(0xFF2D2621),
        surfaceContainer: const Color(0xFF26201C),
        surfaceContainerHigh: const Color(0xFF342C26),
        surfaceContainerHighest: const Color(0xFF3B322B),
        outlineVariant: const Color(0xFF3D342D),
      );

  static ThemeData get light => _build(lightScheme);
  static ThemeData get dark => _build(darkScheme);

  static ThemeData _build(ColorScheme scheme) => ThemeData(
    colorScheme: scheme,
    fontFamily: fontFamily,
    // 影で浮かせず、生成りの上に細い線で置く (紙に貼ったカードのように)
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    // 見出しは左に寄せて太く。スクロールしても色を変えず、生成りのまま
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 20,
      titleTextStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
    ),
  );
}
