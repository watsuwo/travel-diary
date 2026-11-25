import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import '../state/app_lock_controller.dart';
import 'format.dart';
import 'text_input_dialog.dart';
import 'unpair_screen.dart';

/// 設定。呼び名・付き合った日・招待コード・アプリロック・ペアの解除。
/// 端末カレンダーの読み取りは、サーバーとつないだあとに足す。
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appControllerProvider).requireValue;
    final pair = data.pair!;
    final controller = ref.read(appControllerProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('設定')),
      body: ListView(
        children: [
          ListTile(
            title: const Text('あなたの呼び名'),
            subtitle: Text(pair.names[data.uid] ?? ''),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () async {
              final name = await showTextInputDialog(
                context,
                title: 'あなたの呼び名',
                initial: pair.names[data.uid] ?? '',
              );
              if (name != null && name.isNotEmpty) {
                await controller.updatePair(myName: name);
              }
            },
          ),
          ListTile(
            title: const Text('付き合った日'),
            subtitle: Text(formatDateWithYear(pair.startedOn)),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: pair.startedOn,
                firstDate: DateTime(1950),
                lastDate: ref.read(clockProvider)(),
              );
              if (picked != null) {
                await controller.updatePair(startedOn: picked);
              }
            },
          ),
          ListTile(
            title: const Text('招待コード'),
            subtitle: SelectableText(pair.inviteCode),
          ),
          ListTile(
            title: const Text('相手'),
            subtitle: Text(
              pair.isComplete
                  ? pair.names[pair.partnerOf(data.uid)] ?? '参加済み'
                  : 'まだ参加していません',
            ),
          ),
          const _AppLockTile(),
          const Divider(),
          if (pair.unpairedAt case final at?)
            ListTile(
              title: const Text('ペアは解除済みです'),
              subtitle: Text('${formatDateWithYear(at)}に解除しました'),
            )
          else
            ListTile(
              key: const Key('settings.unpair'),
              title: Text(
                'ペアを解除する',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const UnpairScreen()),
              ),
            ),
        ],
      ),
    );
  }
}

/// アプリロックのオン・オフ。この端末だけの設定 (相手の端末には効かない)。
class _AppLockTile extends ConsumerWidget {
  const _AppLockTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(appLockProvider.select((s) => s.enabled));
    return SwitchListTile(
      key: const Key('settings.appLock'),
      title: const Text('アプリロック（Face ID・指紋など）'),
      subtitle: const Text('開くときと、30秒以上ほかのアプリにいたあとに本人確認をします。この端末だけの設定です。'),
      value: enabled,
      onChanged: (on) async {
        final lock = ref.read(appLockProvider.notifier);
        if (!on) {
          await lock.disable();
          return;
        }
        final result = await lock.enable();
        if (!context.mounted) return;
        switch (result) {
          case EnableResult.enabled:
            ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('アプリロックをオンにしました')));
          case EnableResult.failed:
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('本人確認ができなかったので、オフのままにしました')),
            );
          case EnableResult.unavailable:
            await showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('アプリロックを使えません'),
                content: const Text(
                  'この端末には Face ID・指紋・パスコードなどの画面ロックが設定されていません。'
                  '端末の設定で画面ロックを設定してから、もう一度オンにしてください。',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('OK'),
                  ),
                ],
              ),
            );
        }
      },
    );
  }
}
