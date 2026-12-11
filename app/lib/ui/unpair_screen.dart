import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/share_files.dart';
import 'app_mark.dart';
import 'consequence_card.dart';

import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/retention.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'format.dart';
import 'l10n.dart';
import 'theme.dart';
import 'section_heading.dart';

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
      appBar: WaveAppBar(title: Text(l.unpairTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          SectionHeading(
            l.unpairIntro,
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 10),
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
            // 数は、ほかの「あと何日」と同じく数字の書体で大きく (読み上げは「あと24日」とまとめて)
            if (days > 0)
              Semantics(
                key: const Key('home.daysUntilDeletion'),
                label: l.unpairedDaysLeft(days),
                excludeSemantics: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(l.daysLeftBefore, style: theme.textTheme.titleMedium),
                    const SizedBox(width: 4),
                    Text(
                      '$days',
                      style: AppTheme.numerals(
                        44,
                        color: theme.colorScheme.onSurface,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(l.daysLeftAfter, style: theme.textTheme.titleMedium),
                  ],
                ),
              )
            else
              Text(
                l.unpairedDeletingSoon,
                key: const Key('home.daysUntilDeletion'),
                style: theme.textTheme.headlineSmall,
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
