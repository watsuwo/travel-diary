// 押して値を選ぶ入力欄 (日付・時刻・誕生日・地図の位置など)。文字の入力欄と同じ形 (左にアイコン、右に ⌄) にそろえる。
// 角の丸み・押したときの波紋・未入力のときの灰色の字を、ここでまとめて決める (docs/DESIGN.md の入力欄の決まり)。
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

class PickField extends StatelessWidget {
  const PickField({
    super.key,
    this.label,
    this.labelText,
    required this.icon,
    required this.value,
    required this.placeholder,
    required this.onTap,
    this.trailing,
    this.decoration,
  });

  /// 見出し ([labelText] の代わりに、「(任意)」付きなどの部品を置くとき)。
  final Widget? label;
  final String? labelText;
  final IconData icon;

  /// 選んだ値の文字。null なら [placeholder] を灰色で出す。
  final String? value;
  final String placeholder;
  final VoidCallback onTap;

  /// 右端。既定は ⌄ (外すボタンなどに替えられる)。
  final Widget? trailing;

  /// 画面ごとの欄の形 (保存シートの欄など)。渡せば、見出し・アイコン・右端の上にこれを使う。
  final InputDecoration? decoration;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final base =
        decoration ??
        InputDecoration(
          label: label,
          labelText: label == null ? labelText : null,
          prefixIcon: Icon(icon),
        );
    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radius),
      onTap: onTap,
      child: InputDecorator(
        decoration: base.copyWith(
          suffixIcon: trailing ?? const Icon(Icons.expand_more),
        ),
        child: Text(
          value ?? placeholder,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: value == null ? scheme.onSurfaceVariant : scheme.onSurface,
          ),
        ),
      ),
    );
  }
}
