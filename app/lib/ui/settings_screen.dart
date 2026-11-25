import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import '../state/app_lock_controller.dart';
import 'format.dart';
import 'l10n.dart';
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
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle)),
      body: ListView(
        children: [
          ListTile(
            title: Text(l.settingsMyName),
            subtitle: Text(pair.names[data.uid] ?? ''),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () async {
              final name = await showTextInputDialog(
                context,
                title: l.settingsMyName,
                initial: pair.names[data.uid] ?? '',
              );
              if (name != null && name.isNotEmpty) {
                await controller.updatePair(myName: name);
              }
            },
          ),
          ListTile(
            title: Text(l.settingsStartedOn),
            subtitle: Text(formatDateWithYear(l, pair.startedOn)),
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
            title: Text(l.settingsInviteCode),
            subtitle: SelectableText(pair.inviteCode),
          ),
          ListTile(
            title: Text(l.settingsPartner),
            subtitle: Text(
              pair.isComplete
                  ? pair.names[pair.partnerOf(data.uid)] ??
                        l.settingsPartnerJoined
                  : l.settingsPartnerNotJoined,
            ),
          ),
          const _AppLockTile(),
          const Divider(),
          if (pair.unpairedAt case final at?)
            ListTile(
              title: Text(l.settingsUnpaired),
              subtitle: Text(l.settingsUnpairedOn(formatDateWithYear(l, at))),
            )
          else
            ListTile(
              key: const Key('settings.unpair'),
              title: Text(
                l.settingsUnpair,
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
    final l = context.l10n;
    return SwitchListTile(
      key: const Key('settings.appLock'),
      title: Text(l.appLockTitle),
      subtitle: Text(l.appLockSubtitle),
      value: enabled,
      onChanged: (on) async {
        final lock = ref.read(appLockProvider.notifier);
        if (!on) {
          await lock.disable();
          return;
        }
        final result = await lock.enable(reason: l.appLockEnableReason);
        if (!context.mounted) return;
        switch (result) {
          case EnableResult.enabled:
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(l.appLockEnabled)));
          case EnableResult.failed:
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(l.appLockEnableFailed)));
          case EnableResult.unavailable:
            await showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(l.appLockUnavailableTitle),
                content: Text(l.appLockUnavailableBody),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      MaterialLocalizations.of(context).okButtonLabel,
                    ),
                  ),
                ],
              ),
            );
        }
      },
    );
  }
}
