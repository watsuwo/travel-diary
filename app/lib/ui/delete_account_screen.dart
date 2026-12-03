import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'consequence_card.dart';
import 'settings_row.dart';

import 'package:material_ui/material_ui.dart';

import '../data/account_service.dart';
import '../domain/retention.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'l10n.dart';
import 'section_heading.dart';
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
    final ok = await showConfirmDialog(
      context,
      title: l.deleteAccountConfirmTitle,
      body: l.deleteAccountConfirmBody,
      cancelLabel: l.commonCancel,
      confirmLabel: l.commonConfirmDelete,
      destructive: true,
      confirmKey: const Key('deleteAccount.confirm'),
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
    final l = context.l10n;
    final account = ref.watch(accountServiceProvider)!;
    final data = ref.watch(appControllerProvider).value;
    final pair = data?.pair;
    final appleReauth =
        account.available.contains(AccountProvider.apple) &&
        account.links.any((a) => a.provider == AccountProvider.apple);
    final consequences = <Consequence>[
      if (pair != null && pair.isComplete && !pair.isUnpaired)
        (
          Icons.link_off,
          l.deleteAccountConsequenceUnpair,
          l.deleteAccountConsequenceUnpairDetail,
          warn: false,
        ),
      if (pair != null)
        (
          Icons.delete_outline,
          l.deleteAccountConsequenceMine,
          l.deleteAccountConsequenceMineDetail,
          warn: false,
        ),
      if (pair != null && pair.isComplete)
        (
          Icons.schedule,
          l.deleteAccountConsequencePartner(retentionDays),
          l.deleteAccountConsequencePartnerDetail(retentionDays),
          warn: false,
        ),
      if (appleReauth)
        (
          Icons.apple,
          l.deleteAccountConsequenceApple,
          l.deleteAccountConsequenceAppleDetail,
          warn: false,
        ),
      (
        Icons.no_accounts_outlined,
        l.deleteAccountConsequenceIrreversible,
        l.deleteAccountConsequenceIrreversibleDetail,
        warn: true,
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l.deleteAccountTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          SectionHeading(
            l.deleteAccountIntro,
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
          ),
          ConsequenceCard(consequences),
          // 残したい投稿は、削除の前にここで書き出せる
          if (pair != null) ...[
            const SizedBox(height: 16),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Builder(
                builder: (context) => SettingsRow(
                  key: const Key('deleteAccount.export'),
                  icon: Icons.ios_share,
                  title: l.unpairedExport,
                  subtitle: l.deleteAccountExportHint,
                  onTap: () => exportMyPosts(context, ref),
                ),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: DestructiveActions(
        submitKey: const Key('deleteAccount.submit'),
        submitLabel: l.deleteAccountSubmit,
        onSubmit: () => _delete(account),
        busy: _busy,
        busyLabel: l.deleteAccountDeleting,
      ),
    );
  }
}
