// 一覧の行の頭のアイコン。月の表の日と同じ色で薄く塗った角丸の四角に入れる
// (docs/DESIGN.md「1 行の形」)。予定・行きたい場所・イベントは青緑、記念日・誕生日はローズ。
// どの一覧でも同じ形にして、名前の始まりをそろえ、種類を形で分かるようにする。
import 'package:material_ui/material_ui.dart';

import 'diary_calendar.dart' show diaryDayFill;
import 'theme.dart';

class IconTile extends StatelessWidget {
  const IconTile({
    super.key,
    required this.icon,
    this.special = false,
    this.muted = false,
    this.size = 36,
  });

  final IconData icon;

  /// 記念日・誕生日 (ローズ)。
  final bool special;

  /// 個人の予定 (灰色。ふたりの予定の青緑と見分ける)。
  final bool muted;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: muted
              ? scheme.surfaceContainerHighest
              : diaryDayFill(scheme, special: special),
          borderRadius: BorderRadius.circular(AppTheme.radius * size / 36),
        ),
        child: Icon(
          icon,
          size: size * 20 / 36,
          color: muted
              ? scheme.onSurfaceVariant
              : special
              ? scheme.tertiary
              : scheme.primary,
        ),
      ),
    );
  }
}
