import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/models.dart';
import '../domain/retention.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'format.dart';
import 'l10n.dart';
import 'section_heading.dart';

/// ファイルを OS の共有シートで渡す。origin は iPad で共有シートを出す位置。テストでは差し替える。
final shareFilesProvider =
    Provider<Future<void> Function(List<String> paths, Rect? origin)>(
      (ref) =>
          (paths, origin) => SharePlus.instance.share(
            ShareParams(
              files: [for (final p in paths) XFile(p)],
              sharePositionOrigin: origin,
            ),
          ),
    );

/// 設定 → ペアを解除する。解除は一方だけでできる (相手の承認は要らない)。
/// 誤操作を防ぐため、この画面で何が起きるかを読んでから、さらに確認のダイアログで解除する。
class UnpairScreen extends ConsumerWidget {
  const UnpairScreen({super.key});

  static List<Consequence> _consequences(AppLocalizations l) => [
    (
      Icons.link_off,
      l.unpairConsequenceSharing,
      l.unpairConsequenceSharingDetail,
      warn: false,
    ),
    (
      Icons.delete_outline,
      l.unpairConsequenceDeletion(retentionDays),
      l.unpairConsequenceDeletionDetail,
      warn: false,
    ),
    (
      Icons.ios_share,
      l.unpairConsequenceExport,
      l.unpairConsequenceExportDetail,
      warn: false,
    ),
    (
      Icons.undo,
      l.unpairConsequenceNoApproval,
      l.unpairConsequenceNoApprovalDetail,
      warn: true,
    ),
  ];

  Future<void> _unpair(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final ok = await showConfirmDialog(
      context,
      title: l.unpairConfirmTitle,
      body: l.unpairConfirmBody,
      cancelLabel: l.commonCancel,
      confirmLabel: l.unpairConfirmSubmit,
      destructive: true,
      confirmKey: const Key('unpair.confirm'),
    );
    if (ok != true) return;
    await ref.read(appControllerProvider.notifier).unpair();
    if (context.mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.unpairTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          SectionHeading(
            l.unpairIntro,
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
          ),
          ConsequenceCard(_consequences(l)),
        ],
      ),
      bottomNavigationBar: DestructiveActions(
        submitKey: const Key('unpair.submit'),
        submitLabel: l.unpairSubmit,
        onSubmit: () => _unpair(context, ref),
      ),
    );
  }
}

/// 解除・削除で起きることの 1 行: アイコン・短い題・説明。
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
class UnpairedCard extends ConsumerWidget {
  const UnpairedCard({super.key, required this.pair});

  final Pair pair;

  Future<void> _startOver(BuildContext context, WidgetRef ref) async {
    final ok = await confirmDelete(
      context,
      body: context.l10n.unpairedStartOverConfirm,
    );
    if (ok) await ref.read(appControllerProvider.notifier).startOver();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final at = pair.unpairedAt!;
    final days = daysUntilDeletion(at, now);
    final theme = Theme.of(context);
    final l = context.l10n;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.unpairedTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              days > 0 ? l.unpairedDaysLeft(days) : l.unpairedDeletingSoon,
              key: const Key('home.daysUntilDeletion'),
              style: theme.textTheme.displaySmall,
            ),
            const SizedBox(height: 4),
            Text(l.unpairedBody(formatDateWithYear(l, deletableAt(at)))),
            const SizedBox(height: 16),
            const ExportMyPostsButton(key: Key('home.export')),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('home.startOver'),
              onPressed: () => _startOver(context, ref),
              child: Text(l.unpairedStartOver),
            ),
          ],
        ),
      ),
    );
  }
}

/// 「自分の投稿を書き出す」。自分が作ったものをファイルにして、OS の共有シートに渡す。
/// ペアを解除したあとのホームと、アカウントの削除の画面で使う。
class ExportMyPostsButton extends ConsumerWidget {
  const ExportMyPostsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final icon = const Icon(Icons.ios_share);
    final label = Text(l.unpairedExport);
    void onPressed() => exportMyPosts(context, ref);
    return FilledButton.icon(icon: icon, label: label, onPressed: onPressed);
  }
}

/// 自分が作ったものをファイルにして、OS の共有シートに渡す。共有シートは [context] の位置から出す (iPad)。
Future<void> exportMyPosts(BuildContext context, WidgetRef ref) async {
  final l = context.l10n;
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  try {
    final result = await ref
        .read(appControllerProvider.notifier)
        .exportMyPosts(questionText: l.question);
    if (result.missingPhotos > 0 && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.exportMissingPhotos(result.missingPhotos))),
      );
    }
    await ref.read(shareFilesProvider)(result.paths, origin);
  } on Object {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.exportFailed)));
    }
  }
}
