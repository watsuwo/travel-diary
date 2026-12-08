import 'package:material_ui/material_ui.dart';

/// 色とフォント。「切符と日付印」: 切符の地紋のような薄い青緑グレーの地に、藍の文字、
/// 日付印の朱を少しだけ。書体は Noto Sans JP、日付・あと何日などの数字だけ幅の狭い
/// Barlow Condensed にする。決めた理由と値の一覧は docs/DESIGN.md の「色」「フォント」「形」。
///
/// [ColorScheme.fromSeed] だけだと、指定した色が自動で別の色にずれるので、
/// 画面に出る色は下で上書きして、指定どおりの値にする。
abstract final class AppTheme {
  /// pubspec.yaml の fonts に入れた Noto Sans JP (太さを変えられる版)。
  /// Flutter は fontWeight をそのまま太さの軸 (wght) に当てるので、太さは普段どおり指定すればよい。
  static const fontFamily = 'NotoSansJP';

  /// 数字だけに使う、幅の狭い書体 (切符の印字のように)。500 と 600 を入れてある。
  /// 日本語の文字は入っていないので、数字と「.」「/」「:」だけに使う ([numerals])。
  static const numeralFamily = 'BarlowCondensed';

  /// 藍 (文字とボタン)。
  static const ai = Color(0xFF1F3A68);

  /// 朱 (日付印・あと何日・記念日)。
  static const shu = Color(0xFFC4352B);

  static final ColorScheme lightScheme = ColorScheme.fromSeed(seedColor: ai)
      .copyWith(
        primary: ai,
        onPrimary: const Color(0xFFFFFFFF),
        // 薄い藍の面 (はじめの画面の上など)
        primaryContainer: const Color(0xFFDDE4EE),
        onPrimaryContainer: const Color(0xFF1D2B45),
        // 強調の面 (「思い出にする？」のカード、選んでいる札)
        secondaryContainer: const Color(0xFFDCE5DA),
        onSecondaryContainer: const Color(0xFF1D2B45),
        // 差し色 (朱)。日付印・あと何日・記念日
        tertiary: shu,
        onTertiary: const Color(0xFFFFFFFF),
        // 地は切符の地紋の色、カードは切符の面
        surface: const Color(0xFFECEFEA),
        onSurface: const Color(0xFF1D2B45),
        onSurfaceVariant: const Color(0xFF56627A),
        surfaceContainerLowest: const Color(0xFFFFFFFF),
        surfaceContainerLow: const Color(0xFFF8FAF6),
        surfaceContainer: const Color(0xFFF8FAF6),
        surfaceContainerHigh: const Color(0xFFE3E8E2),
        surfaceContainerHighest: const Color(0xFFDAE0D9),
        outline: const Color(0xFF8C978C),
        outlineVariant: const Color(0xFFCBD3CB),
        // 危ない操作とエラー (紅)。朱 (日付印) と見分けるよう、青みに寄せて暗くする。文字と線にだけ使い、塗らない
        error: const Color(0xFF9F1D3C),
        onError: const Color(0xFFFFFFFF),
        errorContainer: const Color(0xFFF5DDE2),
        onErrorContainer: const Color(0xFF4A0A1A),
      );

  static final ColorScheme darkScheme =
      ColorScheme.fromSeed(seedColor: ai, brightness: Brightness.dark).copyWith(
        primary: const Color(0xFFAFC4EC),
        onPrimary: const Color(0xFF0F1C33),
        primaryContainer: const Color(0xFF2B3B58),
        onPrimaryContainer: const Color(0xFFE6ECF7),
        secondaryContainer: const Color(0xFF2A3646),
        onSecondaryContainer: const Color(0xFFDDE5F1),
        tertiary: const Color(0xFFF2897C),
        onTertiary: const Color(0xFF3A0D08),
        surface: const Color(0xFF141A22),
        onSurface: const Color(0xFFE4E9F0),
        onSurfaceVariant: const Color(0xFFA3ADBD),
        surfaceContainerLowest: const Color(0xFF10151C),
        surfaceContainerLow: const Color(0xFF1D2530),
        surfaceContainer: const Color(0xFF19202A),
        surfaceContainerHigh: const Color(0xFF242D39),
        surfaceContainerHighest: const Color(0xFF2B3542),
        outline: const Color(0xFF6B7687),
        outlineVariant: const Color(0xFF2E3744),
        error: const Color(0xFFFF9EB3),
        onError: const Color(0xFF55102A),
        errorContainer: const Color(0xFF5C1A2E),
        onErrorContainer: const Color(0xFFFFD9E0),
      );

  static ThemeData get light => _build(lightScheme, TicketColors.light);
  static ThemeData get dark => _build(darkScheme, TicketColors.dark);

  /// 角の丸み。切符のように小さく。カード・入力欄・ボタンは 6、ダイアログとシートは 12。
  static const radius = 6.0;
  static const sheetRadius = 12.0;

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

  static final _buttonShape = WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
  );

  static ThemeData _build(ColorScheme scheme, TicketColors ticket) {
    final base = ThemeData(colorScheme: scheme, fontFamily: fontFamily);
    return base.copyWith(
      extensions: [ticket],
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
      // 下のタブ: 切符の面の地。選んだタブは丸い面で囲まず、名前を太く藍に (上の線は home_shell.dart)
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: Colors.transparent,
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
                ? scheme.onSurface
                : scheme.onSurfaceVariant,
          ),
        ),
      ),
      // 入力欄: 白い地に細い線、角の丸み 6。選んでいる欄は藍の線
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
      // 影で浮かせず、地の上に細い線で置く (切符の面のように)。角の丸みは小さく
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        margin: const EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      // ボタンは角の小さい四角 (丸く膨らませない)
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(shape: _buttonShape),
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
        style: ButtonStyle(shape: _buttonShape),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(shape: _buttonShape),
      ),
      // 札: 選んでいるものは藍で塗り、文字を白く太く (選んだ日・切り替えと同じ。docs/DESIGN.md「色」)。
      // 前は強調の面 (secondaryContainer) で、地の色とほとんど変わらず、選んでいるのが分からなかった
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.outlineVariant,
          ),
        ),
        color: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerLow,
        ),
        checkmarkColor: scheme.onPrimary,
        // 色だけを状態で変える (文字の形ごと状態で変えると、押すだけの札 (並べ替え) の文字が白くなった)
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? scheme.onSurface.withValues(alpha: 0.38)
                : states.contains(WidgetState.selected)
                ? scheme.onPrimary
                : scheme.onSurface,
          ),
        ),
      ),
      // 切り替え (手帳を作る・参加する): 札と同じく、選んでいる方を藍で塗る
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: _buttonShape,
          side: WidgetStatePropertyAll(BorderSide(color: scheme.primary)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.surfaceContainerLow,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.onPrimary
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
      // ダイアログ: 切符の面の地。見出しは太く、説明は少し薄く (docs/DESIGN.md「ダイアログ」)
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
      // 見出しは左に寄せて太く。スクロールしても色を変えず、地のまま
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
      // 追加ボタン: 藍の四角 (丸く膨らませない)
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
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

/// 切符の部品の色 ([Theme.of] の extensions から取る)。
@immutable
class TicketColors extends ThemeExtension<TicketColors> {
  const TicketColors({
    required this.face,
    required this.jimon,
    required this.edge,
    required this.perforation,
    required this.stamp,
  });

  /// 切符の面。
  final Color face;

  /// 面の地紋 (斜めの細い線)。
  final Color jimon;

  /// 切符の縁の線。
  final Color edge;

  /// 半券の切り取り線 (点線)。
  final Color perforation;

  /// 日付印の朱。
  final Color stamp;

  static const light = TicketColors(
    face: Color(0xFFF8FAF6),
    jimon: Color(0xFFE4EBE3),
    edge: Color(0xFFCBD3CB),
    perforation: Color(0xFFB3BEB2),
    stamp: AppTheme.shu,
  );

  static const dark = TicketColors(
    face: Color(0xFF1D2530),
    jimon: Color(0xFF232C38),
    edge: Color(0xFF2E3744),
    perforation: Color(0xFF465163),
    stamp: Color(0xFFF2897C),
  );

  static TicketColors of(BuildContext context) =>
      Theme.of(context).extension<TicketColors>() ?? light;

  @override
  TicketColors copyWith({
    Color? face,
    Color? jimon,
    Color? edge,
    Color? perforation,
    Color? stamp,
  }) => TicketColors(
    face: face ?? this.face,
    jimon: jimon ?? this.jimon,
    edge: edge ?? this.edge,
    perforation: perforation ?? this.perforation,
    stamp: stamp ?? this.stamp,
  );

  @override
  TicketColors lerp(TicketColors? other, double t) {
    if (other == null) return this;
    return TicketColors(
      face: Color.lerp(face, other.face, t)!,
      jimon: Color.lerp(jimon, other.jimon, t)!,
      edge: Color.lerp(edge, other.edge, t)!,
      perforation: Color.lerp(perforation, other.perforation, t)!,
      stamp: Color.lerp(stamp, other.stamp, t)!,
    );
  }
}
