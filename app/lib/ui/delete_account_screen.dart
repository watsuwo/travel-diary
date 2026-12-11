import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_mark.dart';
import 'consequence_card.dart';
import 'settings_row.dart';

import 'package:material_ui/material_ui.dart';

import '../data/account_service.dart';
import '../domain/retention.dart';
import '../state/app_controller.dart';
import 'confirm.dart';
import 'photo_key_screen.dart';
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
    final sharing = pair != null && !pair.isUnpaired;
    final before = <Widget>[
      // 写真の鍵があるのはサーバーにつないだ版だけ (設定の「写真の鍵」と同じ)
      if (sharing && ref.read(appControllerProvider.notifier).canJoinByCode)
        SettingsRow(
          key: const Key('deleteAccount.photoKey'),
          icon: Icons.key_outlined,
          title: l.deleteAccountBeforeKey,
          subtitle: l.deleteAccountBeforeKeyDetail,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const PhotoKeyScreen()),
          ),
        ),
      if (pair != null)
        Builder(
          builder: (context) => SettingsRow(
            key: const Key('deleteAccount.export'),
            icon: Icons.ios_share,
            title: l.unpairedExport,
            subtitle: l.deleteAccountExportHint,
            onTap: () => exportMyPosts(context, ref),
          ),
        ),
      // 相手の投稿は書き出しに入らないので、残したい写真は端末に保存してもらう (押す先はないので › を出さない)
      if (pair != null && pair.isComplete)
        SettingsRow(
          key: const Key('deleteAccount.partnerPhotos'),
          icon: Icons.photo_library_outlined,
          title: l.deleteAccountBeforePartnerPhotos,
          subtitle: l.deleteAccountBeforePartnerPhotosDetail,
          trailing: const SizedBox.shrink(),
        ),
    ];
    return Scaffold(
      appBar: WaveAppBar(title: Text(l.deleteAccountTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          // 削除の前にしておくこと (2026-12-10)。機種変更なら削除しなくてよいこと (写真の鍵を控える)、
          // 自分の投稿の書き出し、書き出しに入らない相手の写真の保存を案内する。
          // 削除のボタンは下に固定してあり、送らずに押せるので、いちばん上に置く
          if (before.isNotEmpty) ...[
            SectionHeading(
              l.deleteAccountBeforeHeading,
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
            ),
            SettingsGroup(before),
          ],
          SectionHeading(
            l.deleteAccountIntro,
            padding: EdgeInsets.fromLTRB(4, before.isEmpty ? 8 : 24, 4, 10),
          ),
          ConsequenceCard(consequences),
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
