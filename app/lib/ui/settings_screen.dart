import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import 'format.dart';
import 'text_input_dialog.dart';
import 'unpair_screen.dart';

/// 設定。呼び名・付き合った日・招待コード・ペアの解除。
/// アプリロック・端末カレンダーの読み取りは、サーバーとつないだあとに足す。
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
