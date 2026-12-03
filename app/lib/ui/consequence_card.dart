// 解除・アカウントの削除の画面で使う、「起きること」のカードと、取り消せない操作のボタン。
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

typedef Consequence = (IconData icon, String title, String detail, {bool warn});

/// 解除・削除の画面の「起きること」のカード。設定の行と同じ形 (左に丸いアイコン、太字の題、灰色の説明)。
/// 元に戻せないことの行 (warn) は赤くする。
class ConsequenceCard extends StatelessWidget {
  const ConsequenceCard(this.items, {super.key});

  final List<Consequence> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: Column(
        children: [
          for (final (i, (icon, title, detail, :warn)) in items.indexed) ...[
            if (i > 0) const Divider(height: 1, indent: 68),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: warn
                        ? scheme.errorContainer
                        : scheme.secondaryContainer,
                    child: Icon(
                      icon,
                      size: 20,
                      color: warn ? scheme.error : scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 2),
                        Text(
                          title,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: warn ? scheme.error : null,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          detail,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 解除・削除の画面の下に固定するボタン: 赤い実行のボタンと「やめる」。
/// [busy] のあいだは、ボタンの代わりに [busyLabel] とくるくるを出す。
class DestructiveActions extends StatelessWidget {
  const DestructiveActions({
    super.key,
    required this.submitKey,
    required this.submitLabel,
    required this.onSubmit,
    this.busy = false,
    this.busyLabel,
  });

  final Key submitKey;
  final String submitLabel;
  final VoidCallback onSubmit;
  final bool busy;
  final String? busyLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: busy
            ? SizedBox(
                height: 52 + 8 + 44,
                child: Semantics(
                  liveRegion: true,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 12),
                      Flexible(child: Text(busyLabel ?? '')),
                    ],
                  ),
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    key: submitKey,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: scheme.error,
                      foregroundColor: scheme.onError,
                    ),
                    onPressed: onSubmit,
                    child: Text(submitLabel),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                      foregroundColor: scheme.onSurfaceVariant,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l.commonCancel),
                  ),
                ],
              ),
      ),
    );
  }
}

/// ペアを解除したあとのホーム。削除までの残り日数、自分の投稿の書き出し、はじめからやり直す。
