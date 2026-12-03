// 設定・アカウント・通知などの画面で使う、設定の行とまとまり (docs/DESIGN.md「設定」)。
import 'package:material_ui/material_ui.dart';

import 'list_filter_widgets.dart' show largeText;

/// 設定のまとまり。白いカードにのせ、行を線で区切る。
/// 設定のまとまり。白いカードに行を並べ、行のあいだに線を引く (アカウントの画面でも使う)。
class SettingsGroup extends StatelessWidget {
  const SettingsGroup(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final (i, c) in children.indexed) ...[
          if (i > 0) const Divider(height: 1, indent: 68),
          c,
        ],
      ],
    ),
  );
}

/// 設定の 1 行。左に丸いアイコン、題と短い説明 (2 行まで)、右に › (または [trailing])。
/// ホームの行と同じ形にそろえる。[destructive] は赤い字 (ペアの解除)。
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    this.icon,
    this.leading,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.destructive = false,
  }) : assert(icon != null || leading != null);

  final IconData? icon;

  /// アイコンの丸の代わりに、左に出すもの (Google のロゴなど、地の色まで決まっているもの)。大きさは丸と同じ 36。
  final Widget? leading;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = destructive ? scheme.error : scheme.primary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            leading ??
                CircleAvatar(
                  radius: 18,
                  backgroundColor: destructive
                      ? scheme.errorContainer
                      : scheme.secondaryContainer,
                  child: Icon(icon, size: 20, color: color),
                ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: destructive ? scheme.error : null,
                    ),
                  ),
                  if (subtitle case final s? when s.isNotEmpty)
                    Text(
                      s,
                      // 文字を大きくしているときは切らずに全部出す (説明が途中で切れて読めなくならないように)
                      maxLines: largeText(context) ? null : 3,
                      overflow: largeText(context)
                          ? null
                          : TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            trailing ??
                Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
