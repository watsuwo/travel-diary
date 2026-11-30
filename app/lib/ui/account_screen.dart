import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/account_service.dart';
import 'delete_account_screen.dart';
import 'l10n.dart';

/// Apple・Google のボタンの文言。
String accountProviderLabel(AppLocalizations l, AccountProvider p) =>
    switch (p) {
      AccountProvider.apple => l.accountContinueWithApple,
      AccountProvider.google => l.accountContinueWithGoogle,
    };

/// Apple・Google のアイコン。
IconData accountProviderIcon(AccountProvider p) => switch (p) {
  AccountProvider.apple => Icons.apple,
  AccountProvider.google => Icons.g_mobiledata,
};

/// 設定の「アカウント」。ログインしているアカウント (Apple・Google) と、アカウントの削除の入口。
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  /// 確かめてからログアウトする。ログアウトしたら、00 ログインの画面に戻る。
  Future<void> _signOut(BuildContext context, AccountService service) async {
    final l = context.l10n;
    final navigator = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.accountSignOutTitle),
        content: Text(l.accountSignOutBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.commonCancel),
          ),
          TextButton(
            key: const Key('account.signOut.confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.accountSignOutSubmit),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await service.signOut();
    navigator.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(accountServiceProvider)!;
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.accountTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l.accountSignedInBody),
          const SizedBox(height: 16),
          for (final a in service.links)
            ListTile(
              key: Key('account.linked.${a.provider.name}'),
              leading: Icon(accountProviderIcon(a.provider)),
              title: Text(switch (a.provider) {
                AccountProvider.apple => 'Apple',
                AccountProvider.google => 'Google',
              }),
              subtitle: a.email == null ? null : Text(a.email!),
            ),
          const SizedBox(height: 16),
          ListTile(
            key: const Key('account.signOut'),
            leading: const Icon(Icons.logout),
            title: Text(l.accountSignOutTile),
            onTap: () => _signOut(context, service),
          ),
          const SizedBox(height: 16),
          // 解除と同じく、赤い字で、ほかの表示から離して置く
          ListTile(
            key: const Key('account.delete'),
            title: Text(
              l.accountDeleteTile,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const DeleteAccountScreen(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
