import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/account_service.dart';
import 'delete_account_screen.dart';
import 'google_logo.dart';
import 'confirm.dart';
import 'settings_screen.dart';
import 'l10n.dart';

/// Apple・Google のボタンの文言。
String accountProviderLabel(AppLocalizations l, AccountProvider p) =>
    switch (p) {
      AccountProvider.apple => l.accountContinueWithApple,
      AccountProvider.google => l.accountContinueWithGoogle,
    };

/// ログインのボタンの印。Apple は Material のアイコン、Google は公式の G。
Widget accountProviderMark(AccountProvider p) => switch (p) {
  AccountProvider.apple => const Icon(Icons.apple, size: 20),
  AccountProvider.google => const GoogleLogo(),
};

/// 設定の「アカウント」。ログインしているアカウント (Apple・Google) と、アカウントの削除の入口。
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  /// 確かめてからログアウトする。ログアウトしたら、00 ログインの画面に戻る。
  Future<void> _signOut(BuildContext context, AccountService service) async {
    final l = context.l10n;
    final navigator = Navigator.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l.accountSignOutTitle,
      body: l.accountSignOutBody,
      cancelLabel: l.commonCancel,
      confirmLabel: l.accountSignOutSubmit,

      confirmKey: const Key('account.signOut.confirm'),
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
      // 設定と同じ形 (白いカード・左に丸いアイコン) にそろえる
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(
              l.accountSignedInBody,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          SettingsGroup([
            for (final a in service.links)
              SettingsRow(
                key: Key('account.linked.${a.provider.name}'),
                icon: a.provider == AccountProvider.apple ? Icons.apple : null,
                // Google の G は、公式の地 (白か黒) の上に置く
                leading: a.provider == AccountProvider.google
                    ? const GoogleLogo(boxed: true)
                    : null,
                title: switch (a.provider) {
                  AccountProvider.apple => 'Apple',
                  AccountProvider.google => 'Google',
                },
                subtitle: a.email,
                trailing: const SizedBox.shrink(),
              ),
            SettingsRow(
              key: const Key('account.signOut'),
              icon: Icons.logout,
              title: l.accountSignOutTile,
              onTap: () => _signOut(context, service),
            ),
          ]),
          const SizedBox(height: 24),
          // 解除と同じく、赤い字で、ほかの表示から離して置く
          SettingsGroup([
            SettingsRow(
              key: const Key('account.delete'),
              icon: Icons.person_remove_outlined,
              title: l.accountDeleteTile,
              destructive: true,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const DeleteAccountScreen(),
                ),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
