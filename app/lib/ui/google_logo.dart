import 'package:material_ui/material_ui.dart';

/// 「Google でログイン」の公式の配色 (https://developers.google.com/identity/branding-guidelines)。
/// ボタンは、明るい画面では白地、暗い画面では黒地にする。G は標準の色のまま、この地の上に置く。
class GoogleButtonColors {
  const GoogleButtonColors._({
    required this.fill,
    required this.stroke,
    required this.text,
    required this.asset,
  });

  final Color fill;
  final Color stroke;
  final Color text;
  final String asset;

  static const light = GoogleButtonColors._(
    fill: Color(0xFFFFFFFF),
    stroke: Color(0xFF747775),
    text: Color(0xFF1F1F1F),
    asset: 'assets/google/g_light.png',
  );
  static const dark = GoogleButtonColors._(
    fill: Color(0xFF131314),
    stroke: Color(0xFF8E918F),
    text: Color(0xFFE3E3E3),
    asset: 'assets/google/g_dark.png',
  );

  static GoogleButtonColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// Google のロゴ (G)。画像は Google の公式の素材から G だけを切り出したもので、自分で描いたり、色や形を変えたりしない。
/// Material のアイコンには G がない (`g_mobiledata` は通信方式の印で、小さな横棒に見える)。
/// [boxed] なら、公式の地 (白か黒) の丸い枠に入れる。ボタンの外 (アカウントの行など) で、地の色を問わず標準の色の G を出すとき。
class GoogleLogo extends StatelessWidget {
  const GoogleLogo({super.key, this.size = 20, this.boxed = false});

  final double size;
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final colors = GoogleButtonColors.of(context);
    final logo = Image.asset(
      colors.asset,
      width: size,
      height: size,
      excludeFromSemantics: true,
    );
    if (!boxed) return logo;
    return Container(
      width: size * 1.8,
      height: size * 1.8,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.fill,
        shape: BoxShape.circle,
        border: Border.all(color: colors.stroke),
      ),
      child: logo,
    );
  }
}
