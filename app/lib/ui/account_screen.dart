import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/account_service.dart';
import '../state/app_controller.dart';
import 'delete_account_screen.dart';
import 'l10n.dart';

/// Apple・Google のボタンの文言。
String accountProviderLabel(AppLocalizations l, AccountProvider p) =>
    switch (p) {
      AccountProvider.apple => l.accountContinueWithApple,
      AccountProvider.google => l.accountContinueWithGoogle,
    };

IconData _icon(AccountProvider p) => switch (p) {
  AccountProvider.apple => Icons.apple,
  AccountProvider.google => Icons.g_mobiledata,
};

/// 設定の「アカウント」。匿名のアカウントに Apple・Google をつなぎ、入れ直してもデータに戻れるようにする。
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  var _busy = false;

  Future<void> _link(AccountService service, AccountProvider p) async {
    setState(() => _busy = true);
    final outcome = await service.link(p);
    if (!mounted) return;
    setState(() => _busy = false);
    final l = context.l10n;
    final message = switch (outcome) {
      LinkOutcome.linked => l.accountLinked,
      LinkOutcome.cancelled => null,
      LinkOutcome.alreadyInUse => l.accountAlreadyInUse,
      LinkOutcome.failed => l.accountLinkFailed,
    };
    if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(accountServiceProvider)!;
    final l = context.l10n;
    final links = service.links;
    final linked = {for (final a in links) a.provider};
    return Scaffold(
      appBar: AppBar(title: Text(l.accountTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(links.isEmpty ? l.accountGuestBody : l.accountLinkedBody),
          const SizedBox(height: 16),
          for (final a in links)
            ListTile(
              key: Key('account.linked.${a.provider.name}'),
              leading: Icon(_icon(a.provider)),
              title: Text(switch (a.provider) {
                AccountProvider.apple => 'Apple',
                AccountProvider.google => 'Google',
              }),
              subtitle: a.email == null ? null : Text(a.email!),
              trailing: const Icon(Icons.check),
            ),
          for (final p in service.available)
            if (!linked.contains(p))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton.icon(
                  key: Key('account.link.${p.name}'),
                  icon: Icon(_icon(p)),
                  label: Text(accountProviderLabel(l, p)),
                  onPressed: _busy ? null : () => _link(service, p),
                ),
              ),
          const SizedBox(height: 32),
          // 解除と同じく、赤い字で、ほかの操作から離して置く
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

/// ペアリングの画面の「前のアカウントでログイン」。入れ直した・機種を変えたときに、つないでおいたアカウントで戻る。
/// ログインできたら、データを読み直す (前のペアがあればホームが出る)。
class RestoreAccountButtons extends ConsumerStatefulWidget {
  const RestoreAccountButtons({super.key});

  @override
  ConsumerState<RestoreAccountButtons> createState() =>
      _RestoreAccountButtonsState();
}

class _RestoreAccountButtonsState extends ConsumerState<RestoreAccountButtons> {
  var _busy = false;

  Future<void> _signIn(AccountService service, AccountProvider p) async {
    setState(() => _busy = true);
    final outcome = await service.signInWith(p);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (outcome) {
      case LinkOutcome.linked:
        // uid が変わったので、新しいアカウントのデータを読み直す
        ref.invalidate(appControllerProvider);
      case LinkOutcome.failed:
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.accountLinkFailed)));
      case LinkOutcome.cancelled || LinkOutcome.alreadyInUse:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(accountServiceProvider);
    if (service == null || service.available.isEmpty) {
      return const SizedBox.shrink();
    }
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l.accountRestoreHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        for (final p in service.available)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton.icon(
              key: Key('account.restore.${p.name}'),
              icon: Icon(_icon(p)),
              label: Text(accountProviderLabel(l, p)),
              onPressed: _busy ? null : () => _signIn(service, p),
            ),
          ),
      ],
    );
  }
}
