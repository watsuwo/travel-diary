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

  /// 祝日の色 (くすんだ青)。予定のテラコッタと取り違えないよう、赤にはしない。文字にも使えるコントラストにする。
  static const holidayLight = Color(0xFF3C6E9F);
  static const holidayDark = Color(0xFF8CB6E0);

  static final ColorScheme lightScheme =
      ColorScheme.fromSeed(seedColor: terracotta).copyWith(
        primary: terracotta,
        onPrimary: const Color(0xFFFFFFFF),
        // 大きなテラコッタの面 (ホームの次のおでかけ・はじめの画面)。ライトはメインの色と同じ
        primaryContainer: terracotta,
        onPrimaryContainer: const Color(0xFFFFFFFF),
        secondaryContainer: const Color(0xFFF7E6D2),
        onSecondaryContainer: const Color(0xFF4D2A12),
        // 差し色 (からし)。記念日の点に使う
        tertiary: const Color(0xFFD9A441),
        onTertiary: const Color(0xFF3A2A00),
        // 背景は生成り、カードは白。地を少し濃くして、白いカードとの差をはっきりさせる
        surface: const Color(0xFFF6F0E5),
        onSurface: const Color(0xFF2E2621),
        onSurfaceVariant: const Color(0xFF72645A),
        surfaceContainerLowest: const Color(0xFFFFFFFF),
        surfaceContainerLow: const Color(0xFFFFFFFF),
        surfaceContainer: const Color(0xFFFFFFFF),
        surfaceContainerHigh: const Color(0xFFEFE7DA),
        surfaceContainerHighest: const Color(0xFFE8DECF),
        outlineVariant: const Color(0xFFE3D6C4),
      );

  static final ColorScheme darkScheme =
      ColorScheme.fromSeed(
        seedColor: terracotta,
        brightness: Brightness.dark,
      ).copyWith(
        primary: const Color(0xFFE58B72),
        onPrimary: const Color(0xFF3A1408),
        // ダークでは大きな面を明るくしすぎないよう、深いテラコッタに明るい文字
        primaryContainer: const Color(0xFF7E3A2A),
        onPrimaryContainer: const Color(0xFFFBE7DE),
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

  /// 文字の大きさと太さ。見出しは太く(700)、本文はふつう(400)にして、差をはっきりさせる。
  /// 日本語の本文は行の間を少し広げる (ほぼ日のサイトのように、ゆったり読めるように)。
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
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );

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
      // 下のタブ: 白い地。選んだタブの名前は太く、テラコッタ
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: scheme.secondaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => base.textTheme.labelMedium?.copyWith(
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w400,
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
        ),
      ),
      // 入力欄: 白い地に細い線、角の丸み 14。選んでいる欄はテラコッタの線
      inputDecorationTheme: InputDecorationTheme(
        // ラベルは入力の前から欄の上に出す (中に出すと、入力した値や「任意」の欄の空の文字と見分けにくい)
        floatingLabelBehavior: FloatingLabelBehavior.always,
        filled: true,
        fillColor: scheme.surfaceContainerLowest,
        border: _field(scheme.outlineVariant),
        enabledBorder: _field(scheme.outlineVariant),
        focusedBorder: _field(scheme.primary, 2),
        errorBorder: _field(scheme.error),
        focusedErrorBorder: _field(scheme.error, 2),
        disabledBorder: _field(scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      // 影で浮かせず、生成りの上に細い線で置く (紙に貼ったカードのように)
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        margin: const EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      // ダイアログ: カードと同じ白い地。見出しは太く、説明は少し薄く (docs/DESIGN.md「ダイアログ」)
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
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
}

/// 祝日の色。ライト・ダークに合わせる (docs/DESIGN.md の「色」)。
extension HolidayColor on ColorScheme {
  Color get holiday => brightness == Brightness.dark
      ? AppTheme.holidayDark
      : AppTheme.holidayLight;
}
