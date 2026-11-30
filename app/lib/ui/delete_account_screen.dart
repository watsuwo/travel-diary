import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/account_service.dart';
import '../domain/retention.dart';
import '../state/app_controller.dart';
import 'l10n.dart';
import 'unpair_screen.dart';

/// 設定 → アカウント → アカウントの削除 (docs/DESIGN.md「アカウントの削除」)。
/// 解除の画面と同じく、何が起きるかを読んでから、さらに確認のダイアログで削除する。
/// 残しておきたい投稿は、ここで先に書き出せる。
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  var _busy = false;

  Future<void> _delete(AccountService account) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.deleteAccountConfirmTitle),
        content: Text(l.deleteAccountConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.commonCancel),
          ),
          TextButton(
            key: const Key('deleteAccount.confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.commonConfirmDelete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    // 消せたら画面が入れ替わる (ログアウトして 00 ログインになる) ので、知らせる先と戻り先を先に取っておく
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    final outcome = await ref
        .read(appControllerProvider.notifier)
        .deleteAccount(account);
    switch (outcome) {
      case DeleteOutcome.deleted:
        navigator.popUntil((route) => route.isFirst);
        messenger.showSnackBar(SnackBar(content: Text(l.deleteAccountDone)));
      case DeleteOutcome.cancelled:
        if (mounted) setState(() => _busy = false);
      case DeleteOutcome.failed:
        if (mounted) setState(() => _busy = false);
        messenger.showSnackBar(SnackBar(content: Text(l.deleteAccountFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    final account = ref.watch(accountServiceProvider)!;
    final data = ref.watch(appControllerProvider).value;
    final pair = data?.pair;
    final appleReauth =
        account.available.contains(AccountProvider.apple) &&
        account.links.any((a) => a.provider == AccountProvider.apple);
    final consequences = <(IconData, String)>[
      if (pair != null && pair.isComplete && !pair.isUnpaired)
        (Icons.link_off, l.deleteAccountConsequenceUnpair),
      if (pair != null) (Icons.delete_outline, l.deleteAccountConsequenceMine),
      if (pair != null && pair.isComplete)
        (Icons.schedule, l.deleteAccountConsequencePartner(retentionDays)),
      (Icons.no_accounts_outlined, l.deleteAccountConsequenceIrreversible),
      if (appleReauth) (Icons.apple, l.deleteAccountConsequenceApple),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l.deleteAccountTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l.deleteAccountIntro, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final (icon, text) in consequences)
            ListTile(leading: Icon(icon), title: Text(text)),
          if (pair != null) ...[
            const SizedBox(height: 16),
            Text(l.deleteAccountExportHint),
            const SizedBox(height: 8),
            const ExportMyPostsButton(outlined: true),
          ],
          const SizedBox(height: 24),
          if (_busy)
            Semantics(
              liveRegion: true,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Flexible(child: Text(l.deleteAccountDeleting)),
                ],
              ),
            )
          else ...[
            FilledButton(
              key: const Key('deleteAccount.submit'),
              style: FilledButton.styleFrom(
                backgroundColor: theme.colorScheme.error,
                foregroundColor: theme.colorScheme.onError,
              ),
              onPressed: () => _delete(account),
              child: Text(l.deleteAccountSubmit),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l.commonCancel),
            ),
          ],
        ],
      ),
    );
  }
}
