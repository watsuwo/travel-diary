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
          const SizedBox(height: 32),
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
