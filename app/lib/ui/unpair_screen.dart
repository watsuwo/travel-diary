import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/models.dart';
import '../domain/retention.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'format.dart';
import 'l10n.dart';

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

  static List<(IconData, String)> _consequences(AppLocalizations l) => [
    (Icons.link_off, l.unpairConsequenceSharing),
    (Icons.person_off_outlined, l.unpairConsequenceNoApproval),
    (Icons.delete_outline, l.unpairConsequenceDeletion(retentionDays)),
    (Icons.ios_share, l.unpairConsequenceExport),
  ];

  Future<void> _unpair(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.unpairConfirmTitle),
        content: Text(l.unpairConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.commonCancel),
          ),
          TextButton(
            key: const Key('unpair.confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.unpairConfirmSubmit),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(appControllerProvider.notifier).unpair();
    if (context.mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.unpairTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l.unpairIntro, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final (icon, text) in _consequences(l))
            ListTile(leading: Icon(icon), title: Text(text)),
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('unpair.submit'),
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: theme.colorScheme.onError,
            ),
            onPressed: () => _unpair(context, ref),
            child: Text(l.unpairSubmit),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.commonCancel),
          ),
        ],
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
      context.l10n.unpairedStartOverConfirm,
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
  const ExportMyPostsButton({super.key, this.outlined = false});

  /// 枠線だけのボタンにする (ほかに主なボタンがある画面で)。
  final bool outlined;

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final icon = const Icon(Icons.ios_share);
    final label = Text(l.unpairedExport);
    void onPressed() => _export(context, ref);
    return outlined
        ? OutlinedButton.icon(icon: icon, label: label, onPressed: onPressed)
        : FilledButton.icon(icon: icon, label: label, onPressed: onPressed);
  }
}
